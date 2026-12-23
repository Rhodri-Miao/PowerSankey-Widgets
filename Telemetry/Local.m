// Local distribution build. Only this file supplies PSRead and PSReset.
// No PowerSankey sensor source, network access, command line tools or helper process.
#import "Bridge.h"
#import "Meters.h"
#import "Energy.h"

static EnergySampler *energy;
static io_connect_t smc;
static NSNumber *previousAC;
static NSTimeInterval lastTick;

static id field(io_registry_entry_t node, CFStringRef name) {
    return CFBridgingRelease(IORegistryEntryCreateCFProperty(node,name,NULL,0));
}
static NSNumber *numeric(id value) {
    return [value isKindOfClass:NSNumber.class] && isfinite([value doubleValue]) ? value : nil;
}
static NSNumber *positive(NSNumber *num) {
    return num.doubleValue>0 && num.doubleValue<1500 ? num : nil;
}
static NSNumber *milliwatts(id value) {
    return positive(@(numeric(value).doubleValue/1000));
}
static NSDictionary *powerSource(void) {
    io_service_t node=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("AppleSmartBattery"));
    if (!node) return @{};
    NSMutableDictionary *out=[NSMutableDictionary dictionary];
    NSNumber *installed=numeric(field(node,CFSTR("BatteryInstalled")));
    if (!installed || installed.boolValue) {
        NSNumber *ac=numeric(field(node,CFSTR("ExternalConnected")));
        NSNumber *percent=numeric(field(node,CFSTR("CurrentCapacity")));
        NSNumber *max=numeric(field(node,CFSTR("MaxCapacity")));
        NSNumber *mv=numeric(field(node,CFSTR("Voltage")));
        NSNumber *ma=numeric(field(node,CFSTR("InstantAmperage"))) ?: numeric(field(node,CFSTR("Amperage")));
        if (percent && max.doubleValue>0 && percent.doubleValue>=0 && percent.doubleValue<=max.doubleValue)
            out[@"percent"]=@(100*percent.doubleValue/max.doubleValue);
        if (ac) out[@"plugged"]=@(ac.boolValue);
        // Some drivers expose negative current in an unsigned container.
        if (ma && mv.doubleValue>0 && mv.doubleValue<30000 && llabs((long long)ma.intValue)<50000) {
            double watts=(double)ma.intValue*mv.doubleValue/1e6;
            if (watts<=0 || ac.boolValue) out[@"battery"]=@(watts);
        }
    }
    id raw=field(node,CFSTR("PowerTelemetryData"));
    if ([raw isKindOfClass:NSDictionary.class]) {
        out[@"system"]=milliwatts(raw[@"SystemLoad"]);
        if ([out[@"plugged"] boolValue]) out[@"adapter"]=milliwatts(raw[@"SystemPowerIn"]);
    }
    IOObjectRelease(node);
    return out;
}

// Match the widget's sign convention. Battery input to the Mac is negative,
// and energy flowing into the battery is a separate output. Do not invent
// component readings to balance sensors with different integration windows.
static NSDictionary *compose(NSDictionary *power, NSDictionary *rails, NSNumber *whole,
                             NSNumber *input, NSNumber *panel, NSNumber *oldAC) {
    NSMutableDictionary *out=[power mutableCopy];
    NSNumber *ac=out[@"plugged"];
    NSNumber *battery=out[@"battery"];
    if (!ac && !battery) out[@"plugged"]=@YES; // Desktop Macs have no battery.
    BOOL changed=ac && oldAC && ac.boolValue!=oldAC.boolValue;
    if (changed) out[@"sourceTransition"]=@YES;
    if ([out[@"plugged"] boolValue] && positive(input)) out[@"adapter"]=input;
    NSNumber *system=positive(whole) ?: positive(out[@"system"]);
    if (!system && battery && ac && !changed && (!ac.boolValue || out[@"adapter"])) {
        system=positive(@([out[@"adapter"] doubleValue]-battery.doubleValue));
        if (system) out[@"derived"]=@YES;
    }
    if (!system) return @{};
    out[@"system"]=system;
    if (!ac && !battery && !out[@"adapter"]) out[@"adapter"]=system;
    double subtotal=0;
    for (NSString *key in @[@"cpu",@"gpu",@"dram",@"ane"]) {
        NSNumber *watts=numeric(rails[key]);
        if (watts && watts.doubleValue>=0 && watts.doubleValue<1000) {
            out[key]=watts;
            subtotal+=watts.doubleValue;
        }
    }
    NSNumber *chip=positive(rails[@"chip"]);
    if (chip && chip.doubleValue>=subtotal) {
        out[@"chip"]=chip;
        out[@"chipComplete"]=@YES;
    } else if (subtotal>0) {
        out[@"chip"]=@(subtotal);
        out[@"chipComplete"]=@NO;
    }
    if (positive(panel)) out[@"display"]=panel;
    double rest=system.doubleValue-[out[@"chip"] doubleValue]-[out[@"display"] doubleValue];
    if (!changed && rest>0 && out[@"chip"]) out[@"other"]=@(rest);
    return out;
}

void PSReset(void) {
    @synchronized(EnergySampler.class) {
        energy=nil;
        if (smc) IOServiceClose(smc);
        smc=IO_OBJECT_NULL;
        previousAC=nil;
        lastTick=0;
    }
}

NSDictionary<NSString *,NSNumber *> *PSRead(void) {
    @synchronized(EnergySampler.class) {
        if (!energy || NSProcessInfo.processInfo.systemUptime-lastTick>8) {
            PSReset();
            smc=openMeter();
            energy=[EnergySampler new];
            [energy read];
            [NSThread sleepForTimeInterval:0.65];
        }
        NSDictionary *rails=[energy read];
        NSDictionary *power=powerSource();
        NSNumber *whole=positive(meter(smc,"PSTR"));
        NSNumber *adapter=positive(meter(smc,"PDTR"));
        if (!power[@"battery"] && !power[@"plugged"]) whole=whole ?: positive(adapter) ?: meter(smc,"PD0R");
        NSNumber *panel=positive(meter(smc,"PBwo")) ?: meter(smc,"PDBR");
        NSMutableDictionary *reading=[compose(power,rails,whole,adapter,panel,previousAC) mutableCopy];
        previousAC=power[@"plugged"];
        lastTick=NSProcessInfo.processInfo.systemUptime;
        if (reading[@"system"]) reading[@"stamp"]=@(NSDate.date.timeIntervalSince1970);
        return reading;
    }
}
