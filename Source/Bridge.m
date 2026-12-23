#import "Bridge.h"
#import "Sensors/Sampler.h"
#import "Sensors/PowerFlow.h"
static NSString *const request=@"io.github.rhodri-miao.PowerSankeyWidgets.request";
static NSString *const preview=@"io.github.rhodri-miao.PowerSankeyWidgets.preview";
static NSString *const answer=@"io.github.rhodri-miao.PowerSankeyWidgets.snapshot";
static PFSampler *sampler;
static NSDictionary *last;
static NSDate *lastDate;
// Both the app and the extension may be their own sampler. Only reuse
// a genuine result from this process under the sampler lock.
static BOOL reusable(NSTimeInterval age) {
    return last[@"stamp"] && age >= 0 && age < 0.85;
}
void PSReset(void){ @synchronized(PFSampler.class) { [sampler resetWindow]; last=nil; lastDate=nil; } }
NSDictionary *PSRead(void) {
    @synchronized(PFSampler.class){
        NSTimeInterval age = -lastDate.timeIntervalSinceNow;
        if (reusable(age)) return last;
        if(!sampler) sampler=[PFSampler new];
        if(!lastDate || age<0 || age>8){
            [sampler resetWindow];[sampler sample];[NSThread sleepForTimeInterval:0.72];
        }
        NSDictionary *raw=[sampler sample];PFFlow f=PFCompute(raw);
        NSMutableDictionary *data=[NSMutableDictionary dictionary];
        for (NSString *key in @[@"system",@"derived",@"adapter",@"battery",@"chip",@"display",@"usb",@"wifi",@"percent",@"stamp",@"plugged",@"present",@"charging",@"sourceTransition",@"chipComplete",@"cpu",@"gpu",@"dram",@"ane"]){
            NSNumber *n=raw[key]; if([n isKindOfClass:NSNumber.class]&&isfinite(n.doubleValue))data[key]=n;
        }
        if(isfinite(f.other))data[@"other"]=@(f.other);
        if(isfinite(f.chip))data[@"chipComplete"]=@(f.chipComplete);
        last=[data copy];lastDate=NSDate.date;return last;
    }
}
#ifndef WIDGET
void PSListen(void (^served)(NSDictionary<NSString *, NSNumber *> *)){
    static dispatch_queue_t queue;
    queue=dispatch_queue_create("io.github.rhodri-miao.PowerSankeyWidgets.read",DISPATCH_QUEUE_SERIAL);
    void (^respond)(NSNotification *) = ^(NSNotification *note){
        NSString *token=note.object;
        if(![token isKindOfClass:NSString.class]||token.length!=36||![[NSUUID alloc] initWithUUIDString:token])return;
        BOOL timeline = [note.name isEqual:request];
        dispatch_async(queue,^{@autoreleasepool{
            NSDictionary *value = PSRead();
            [NSDistributedNotificationCenter.defaultCenter postNotificationName:answer object:token userInfo:value deliverImmediately:YES];
            if (timeline) dispatch_async(dispatch_get_main_queue(), ^{ served(value); });
        }});
    };
    for (NSString *name in @[request,preview]) {
        [NSDistributedNotificationCenter.defaultCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:respond];
    }
}
#endif
NSDictionary *PSRequest(BOOL timeline) {
    // Reuse a recent local fallback across back-to-back requests for
    // different widgets instead of paying a second host timeout.
    @synchronized(PFSampler.class) {
        if (reusable(-lastDate.timeIntervalSinceNow)) return last;
    }
    NSString *token=NSUUID.UUID.UUIDString;
    dispatch_semaphore_t sem=dispatch_semaphore_create(0);
    __block NSDictionary *received=nil;
    NSDistributedNotificationCenter *center=NSDistributedNotificationCenter.defaultCenter;
    id observer=[center addObserverForName:answer object:token queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
        if(![n.object isEqual:token])return;
        NSMutableDictionary *result=[NSMutableDictionary dictionary];
        for(NSString *k in @[@"system",@"derived",@"adapter",@"battery",@"chip",@"display",@"usb",@"wifi",@"percent",@"stamp",@"plugged",@"present",@"charging",@"sourceTransition",@"chipComplete",@"cpu",@"gpu",@"dram",@"ane",@"other"]){
            NSNumber *value=n.userInfo[k];
            if([value isKindOfClass:NSNumber.class]&&isfinite(value.doubleValue)&&
                ([k isEqual:@"stamp"]?fabs(NSDate.date.timeIntervalSince1970-value.doubleValue)<10:fabs(value.doubleValue)<1000))result[k]=value;
        }
        if(result[@"stamp"]){
            @synchronized(token) { received=[result copy]; }
            dispatch_semaphore_signal(sem);
        }
    }];
    // Keep posts from the sandboxed widget free of userInfo.
    [center postNotificationName:(timeline ? request : preview) object:token userInfo:nil deliverImmediately:YES];
    long timeout=dispatch_semaphore_wait(sem,dispatch_time(DISPATCH_TIME_NOW,1800*NSEC_PER_MSEC));
    [center removeObserver:observer];
    if (!timeout) { @synchronized(token) { return received; } }
    return PSRead();
}
