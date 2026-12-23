// Read-only SMC power meters. FourCC keys and message layout follow macmon (MIT).
// No arbitrary commands are exposed and no sensor values are written.
#import <IOKit/IOKitLib.h>
#import <Foundation/Foundation.h>

typedef struct {
    uint32_t key;
    uint8_t reserved[24];
    struct { uint32_t size, type; uint8_t attributes; } info;
    uint8_t result, status, operation;
    uint32_t index;
    uint8_t value[32];
} MeterPacket;
_Static_assert(sizeof(MeterPacket)==80, "SMC ABI");

static io_connect_t openMeter(void) {
    io_iterator_t items = IO_OBJECT_NULL;
    io_connect_t handle = IO_OBJECT_NULL;
    if (IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleSMC"), &items) != KERN_SUCCESS) return handle;
    io_service_t item;
    while (!handle && (item = IOIteratorNext(items))) {
        io_name_t name = {0};
        if (IORegistryEntryGetName(item, name)==KERN_SUCCESS && !strcmp(name, "AppleSMCKeysEndpoint")) {
            if (IOServiceOpen(item, mach_task_self(), 0, &handle)!=KERN_SUCCESS) handle=IO_OBJECT_NULL;
        }
        IOObjectRelease(item);
    }
    IOObjectRelease(items);
    return handle;
}

static NSNumber *meter(io_connect_t device, const char name[4]) {
    if (!device) return nil;
    MeterPacket request = { .operation=9 }, result = {0};
    memcpy(&request.key,name,4);
    request.key = CFSwapInt32BigToHost(request.key);
    size_t size=sizeof(result);
    if (IOConnectCallStructMethod(device,2,&request,sizeof(request),&result,&size)!=KERN_SUCCESS ||
        size!=sizeof(result) || result.result!=0 || result.info.size!=4 || result.info.type!=0x666c7420) return nil;
    request.operation=5;
    request.info=result.info;
    if (IOConnectCallStructMethod(device,2,&request,sizeof(request),&result,&size)!=KERN_SUCCESS ||
        size!=sizeof(result) || result.result!=0) return nil;
    float watts;
    memcpy(&watts,result.value,4);
    return isfinite(watts) && watts>=0 && watts<1500 ? @(watts) : nil;
}
