// Energy counters are optional. The host still shows system power when a driver
// does not publish them. IOReport schema adapted from macmon (MIT), see notices.
#import "Channels.h"

extern CFDictionaryRef IOReportCopyAllChannels(uint64_t, uint64_t);
extern CFTypeRef IOReportCreateSubscription(void *, CFMutableDictionaryRef, CFMutableDictionaryRef *, uint64_t, CFTypeRef);
extern CFDictionaryRef IOReportCreateSamples(CFTypeRef, CFMutableDictionaryRef, CFTypeRef);
extern CFDictionaryRef IOReportCreateSamplesDelta(CFDictionaryRef, CFDictionaryRef);
extern CFStringRef IOReportChannelGetChannelName(CFDictionaryRef);
extern CFStringRef IOReportChannelGetGroup(CFDictionaryRef);
extern CFStringRef IOReportChannelGetUnitLabel(CFDictionaryRef);
extern int64_t IOReportSimpleGetIntegerValue(CFDictionaryRef, int32_t);

static NSString *counterName(NSString *name) {
    if ([name hasSuffix:@"CPU Energy"]) return @"cpu";
    if ([name isEqual:@"GPU Energy"]) return @"gpu";
    if ([name hasPrefix:@"ANE"]) return @"ane";
    if ([name hasPrefix:@"DRAM"]) return @"dram";
    if ([name isEqual:@"Package Energy"]) return @"chip";
    return nil;
}

static NSArray *aggregateChannels(void) {
    if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion != 27) return nil;
    io_service_t driver = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleCLPC"));
    if (!driver) return nil;
    NSString *bundle = CFBridgingRelease(IORegistryEntryCreateCFProperty(driver,CFSTR("CFBundleIdentifier"),NULL,0));
    uint64_t entry=0;
    IORegistryEntryGetRegistryEntryID(driver,&entry);
    IOObjectRelease(driver);
    if (!entry || ![bundle isKindOfClass:NSString.class]) return nil;
    const uint32_t indexes[]={16,25,24,26,9};
    NSArray *names=@[@"CPU Energy",@"GPU Energy",@"ANE",@"DRAM",@"Package Energy"];
    for (size_t i=0; i<sizeof(channelMap)/sizeof(channelMap[0]); i++) {
        if (![channelMap[i].driver isEqual:bundle]) continue;
        NSMutableArray *list=[NSMutableArray array];
        for (size_t j=0; j<names.count; j++) {
            uint64_t identity=((uint64_t)indexes[j]<<32) | channelMap[i].counters[j];
            // IOReport simple integer, power category, one element. Unit is nanojoules.
            [list addObject:[@{
                @"DriverID":@(entry), @"DriverName":@"AppleCLPC",
                @"IOReportGroupName":@"CLPC", @"IOReportSubGroupName":@"Energy Counters",
                @"IOReportChannelInfo":@{@"IOReportChannelUnit":@(0x0300007600000000LL)},
                @"LegendChannel":@[@(identity),@(0x100020001LL),names[j]]
            } mutableCopy]];
        }
        return list;
    }
    return nil;
}

@interface EnergySampler : NSObject
- (NSDictionary *)read;
@end

@implementation EnergySampler {
    CFTypeRef _subscription;
    CFMutableDictionaryRef _selected;
    CFDictionaryRef _last;
    NSTimeInterval _time;
}
- (instancetype)init {
    if (!(self=[super init])) return nil;
    NSDictionary *all=CFBridgingRelease(IOReportCopyAllChannels(0,0));
    if (!all) return self;
    NSArray *specific=aggregateChannels();
    NSMutableArray *general=[NSMutableArray array];
    for (NSDictionary *item in all[@"IOReportChannels"]) {
        CFDictionaryRef c=(__bridge CFDictionaryRef)item;
        if (![(__bridge NSString *)IOReportChannelGetGroup(c) isEqual:@"Energy Model"]) continue;
        if (counterName((__bridge NSString *)IOReportChannelGetChannelName(c))) [general addObject:item];
    }
    for (NSArray *list in @[specific ?: @[],general]) {
        if (!list.count) continue;
        NSMutableDictionary *query=[all mutableCopy];
        query[@"IOReportChannels"]=[list mutableCopy];
        CFMutableDictionaryRef selected=NULL;
        CFTypeRef subscription=IOReportCreateSubscription(NULL,(__bridge CFMutableDictionaryRef)query,&selected,0,NULL);
        if (subscription && selected && [(__bridge NSDictionary *)selected objectForKey:@"IOReportChannels"] &&
            [[(__bridge NSDictionary *)selected objectForKey:@"IOReportChannels"] count]>0) {
            _subscription=subscription;
            _selected=selected;
            break;
        }
        if (subscription) CFRelease(subscription);
        if (selected) CFRelease(selected);
    }
    return self;
}
- (void)dealloc {
    if (_last) CFRelease(_last);
    if (_subscription) CFRelease(_subscription);
    if (_selected) CFRelease(_selected);
}
- (NSDictionary *)read {
    if (!_subscription) return @{};
    CFDictionaryRef current=IOReportCreateSamples(_subscription,_selected,NULL);
    if (!current) return @{};
    NSTimeInterval now=NSProcessInfo.processInfo.systemUptime, seconds=now-_time;
    NSDictionary *difference=nil;
    if (_last) {
        if (seconds>0.12 && seconds<9) difference=CFBridgingRelease(IOReportCreateSamplesDelta(_last,current));
        CFRelease(_last);
    }
    _last=current;
    _time=now;
    NSMutableDictionary *values=[NSMutableDictionary dictionary];
    for (NSDictionary *item in difference[@"IOReportChannels"]) {
        CFDictionaryRef c=(__bridge CFDictionaryRef)item;
        NSString *key=counterName((__bridge NSString *)IOReportChannelGetChannelName(c));
        if (!key) continue;
        NSString *units=[(__bridge NSString *)IOReportChannelGetUnitLabel(c)
                         stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        double scale=[units isEqual:@"nJ"] ? 1e-9 : [units isEqual:@"uJ"] ? 1e-6 : [units isEqual:@"mJ"] ? 1e-3 : 0;
        int64_t delta=IOReportSimpleGetIntegerValue(c,0);
        if (delta<0 || !scale) continue;
        double watts=delta*scale/seconds;
        if (isfinite(watts) && watts<1000) values[key]=@([values[key] doubleValue]+watts);
    }
    return values;
}
@end
