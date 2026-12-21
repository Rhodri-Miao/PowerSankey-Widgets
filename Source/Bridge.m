#import "Bridge.h"
#import "Sensors/Sampler.h"
#import "Sensors/PowerFlow.h"
static NSString *const request=@"io.github.rhodri-miao.PowerSankeyWidgets.request";
static NSString *const answer=@"io.github.rhodri-miao.PowerSankeyWidgets.snapshot";
static PFSampler *sampler;
static NSDictionary *last;
static NSDate *lastDate;
void PSReset(void){ @synchronized(PFSampler.class) { [sampler resetWindow]; last=nil; lastDate=nil; } }
NSDictionary *PSRead(void) {
    @synchronized(PFSampler.class){
        if (last && -lastDate.timeIntervalSinceNow<0.85) return last;
        if(!sampler) sampler=[PFSampler new];
        if(!lastDate || -lastDate.timeIntervalSinceNow>8){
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
void PSListen(void){
    static dispatch_queue_t queue;
    queue=dispatch_queue_create("io.github.rhodri-miao.PowerSankeyWidgets.read",DISPATCH_QUEUE_SERIAL);
    [NSDistributedNotificationCenter.defaultCenter addObserverForName:request object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        NSString *token=note.object;
        if(![token isKindOfClass:NSString.class]||token.length!=36||![[NSUUID alloc] initWithUUIDString:token])return;
        dispatch_async(queue,^{@autoreleasepool{
            [NSDistributedNotificationCenter.defaultCenter postNotificationName:answer object:token userInfo:PSRead() deliverImmediately:YES];
        }});
    }];
}
#endif
NSDictionary *PSRequest(void) {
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
        if(result[@"stamp"]){received=[result copy];dispatch_semaphore_signal(sem);}
    }];
    [center postNotificationName:request object:token userInfo:nil deliverImmediately:YES];
    dispatch_semaphore_wait(sem,dispatch_time(DISPATCH_TIME_NOW,1800*NSEC_PER_MSEC));
    [center removeObserver:observer];
    return received?:PSRead();
}
