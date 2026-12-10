#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <IOKit/IOKitLib.h>
#import <dlfcn.h>

// Private IOHIDEventSystemClient declarations
typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;
typedef void (*IOHIDEventSystemClientPropertyChangedCallback)(
    void * _Nullable target,
    void * _Nullable context,
    CFStringRef _Nonnull property,
    CFTypeRef _Nullable value
);

extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreateWithType(
    CFAllocatorRef _Nullable allocator,
    int type,
    CFDictionaryRef _Nullable attributes
);
extern void IOHIDEventSystemClientSetMatching(
    IOHIDEventSystemClientRef client,
    CFDictionaryRef _Nullable match
);
extern void IOHIDEventSystemClientRegisterPropertyChangedCallback(
    IOHIDEventSystemClientRef client,
    CFStringRef property,
    IOHIDEventSystemClientPropertyChangedCallback callback,
    void * _Nullable target,
    void * _Nullable context
);
extern void IOHIDEventSystemClientScheduleWithDispatchQueue(
    IOHIDEventSystemClientRef client,
    dispatch_queue_t queue
);

@interface DFRBrightnessClient : NSObject
- (BOOL)initializeHID;
- (NSInteger)displayState;
- (NSInteger)getDimmingStep;
- (BOOL)turnOn;
- (BOOL)dimToStep:(NSInteger)step withPeriod:(float)period;
- (void)scheduleWithDispatchQueue:(dispatch_queue_t)queue;
- (void)unscheduleWithDispatchQueue:(dispatch_queue_t)queue;
- (void)registerDisplayStateUpdateCallbackWithBlock:(void (^)(NSInteger state))block;
- (void)unregisterDisplayStateUpdateCallback;
@end

static DFRBrightnessClient *gDFRClient = nil;
static Class gDFRClass = Nil;
static io_service_t gRootDomain = IO_OBJECT_NULL;
static BOOL gWasLidClosed = NO;
static BOOL gWasDisplayAsleep = NO;

static void scheduleBurstCheck(void);

// On degraded Touch Bars every state below full brightness flickers: dimming steps 2-4 and
// "off" alike. So the Touch Bar is held at full brightness whenever the Mac is awake, including
// while the screen is asleep or locked. The only exception is a closed lid.
static BOOL isLidClosed(void) {
    if (gRootDomain == IO_OBJECT_NULL) {
        gRootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"));
        if (gRootDomain == IO_OBJECT_NULL) {
            return NO;
        }
    }
    CFTypeRef val = IORegistryEntryCreateCFProperty(gRootDomain, CFSTR("AppleClamshellState"), kCFAllocatorDefault, 0);
    BOOL closed = val != NULL && CFGetTypeID(val) == CFBooleanGetTypeID() && CFBooleanGetValue((CFBooleanRef)val);
    if (val != NULL) {
        CFRelease(val);
    }
    return closed;
}

static void initDFRClient(void) {
    if (gDFRClient != nil) {
        [gDFRClient unregisterDisplayStateUpdateCallback];
        [gDFRClient unscheduleWithDispatchQueue:dispatch_get_main_queue()];
        gDFRClient = nil;
    }
    gDFRClient = [[gDFRClass alloc] init];
    if (!gDFRClient) {
        return;
    }
    [gDFRClient initializeHID];
    [gDFRClient scheduleWithDispatchQueue:dispatch_get_main_queue()];
    [gDFRClient registerDisplayStateUpdateCallbackWithBlock:^(NSInteger state) {
        if (state != 2) {
            scheduleBurstCheck();
        }
    }];
}

static void ensureTouchBarAwake(void) {
    @autoreleasepool {
        if (isLidClosed()) {
            gWasLidClosed = YES;
            return;
        }

        // Re-create the client when the lid opens or the display wakes, since a system sleep can leave it stale.
        BOOL displayAsleep = CGDisplayIsAsleep(CGMainDisplayID());
        BOOL reinit = gDFRClient == nil || gWasLidClosed || (gWasDisplayAsleep && !displayAsleep);
        gWasLidClosed = NO;
        gWasDisplayAsleep = displayAsleep;
        if (reinit) {
            initDFRClient();
        }
        if (gDFRClient == nil) {
            return;
        }

        NSInteger state = [gDFRClient displayState];
        NSInteger step = [gDFRClient getDimmingStep];

        if (state != 2) {
            if (![gDFRClient turnOn]) {
                initDFRClient();
                [gDFRClient turnOn];
            }
        }
        if (step != 1) {
            if (![gDFRClient dimToStep:1 withPeriod:0.0f]) {
                initDFRClient();
                [gDFRClient dimToStep:1 withPeriod:0.0f];
            }
        }
    }
}

static void scheduleBurstCheck(void) {
    int delaysMs[] = { 30, 150, 500 };
    for (size_t i = 0; i < sizeof(delaysMs) / sizeof(delaysMs[0]); i++) {
        dispatch_after(
            dispatch_time(DISPATCH_TIME_NOW, (int64_t)delaysMs[i] * NSEC_PER_MSEC),
            dispatch_get_main_queue(),
            ^{ ensureTouchBarAwake(); }
        );
    }
}

static void hidActivityCallback(void *target, void *context, CFStringRef property, CFTypeRef value) {
    (void)target;
    (void)context;
    (void)property;
    (void)value;
    scheduleBurstCheck();
}

int main(int argc, const char *argv[]) {
    (void)argc;
    (void)argv;
    @autoreleasepool {
        void *handle = dlopen("/System/Library/PrivateFrameworks/DFRBrightness.framework/DFRBrightness", RTLD_LAZY);
        if (!handle) {
            NSLog(@"Failed to load DFRBrightness.framework: %s", dlerror());
            return 1;
        }

        gDFRClass = NSClassFromString(@"DFRBrightnessClient");
        if (!gDFRClass) {
            NSLog(@"DFRBrightnessClient class not found");
            return 1;
        }

        initDFRClient();
        if (!gDFRClient) {
            NSLog(@"Failed to instantiate DFRBrightnessClient");
            return 1;
        }

        IOHIDEventSystemClientRef hidClient = IOHIDEventSystemClientCreateWithType(kCFAllocatorDefault, 1, NULL);
        if (hidClient) {
            NSDictionary *match = @{
                @"DeviceUsagePage": @(0xFFFF),
                @"DeviceUsage": @(0xFFFF)
            };
            IOHIDEventSystemClientSetMatching(hidClient, (__bridge CFDictionaryRef)match);
            IOHIDEventSystemClientRegisterPropertyChangedCallback(
                hidClient,
                CFSTR("HIDActivityNotification"),
                hidActivityCallback,
                NULL,
                NULL
            );
            IOHIDEventSystemClientScheduleWithDispatchQueue(hidClient, dispatch_get_main_queue());
        }

        dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_timer(
            timer,
            dispatch_time(DISPATCH_TIME_NOW, 0),
            1 * NSEC_PER_SEC,
            200 * NSEC_PER_MSEC
        );
        dispatch_source_set_event_handler(timer, ^{
            ensureTouchBarAwake();
        });
        dispatch_resume(timer);

        ensureTouchBarAwake();
        dispatch_main();
    }
    return 0;
}
