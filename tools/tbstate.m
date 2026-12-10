// tbstate: read-only Touch Bar state logger. Prints a line whenever any watched value changes
// (and a heartbeat every minute). Polls every 100 ms. Usage: ./build/tbstate >> tbstate.log
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <IOKit/ps/IOPowerSources.h>
#import <dlfcn.h>
extern CFDictionaryRef CGSessionCopyCurrentDictionary(void);
@interface DFRBrightnessClient : NSObject
- (BOOL)initializeHID; - (NSInteger)displayState; - (NSInteger)getDimmingStep; - (NSInteger)harmonyState;
@end
static NSString *power(void) {
    CFTypeRef info = IOPSCopyPowerSourcesInfo(); if (!info) return @"?";
    NSString *s = [(__bridge NSString *)IOPSGetProvidingPowerSourceType(info) copy]; CFRelease(info);
    return [s isEqual:@"AC Power"] ? @"AC" : [s isEqual:@"Battery Power"] ? @"BATT" : s;
}
int main(void) { @autoreleasepool {
    setvbuf(stdout, NULL, _IOLBF, 0);
    dlopen("/System/Library/PrivateFrameworks/DFRBrightness.framework/DFRBrightness", RTLD_NOW);
    DFRBrightnessClient *c = [[NSClassFromString(@"DFRBrightnessClient") alloc] init];
    printf("initializeHID=%d\n", [c initializeHID]);
    __block NSString *last = nil; __block int beat = 0;
    NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"HH:mm:ss.SSS";
    dispatch_source_t t = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(t, DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC, 10 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(t, ^{ @autoreleasepool {
        BOOL locked = NO, console = YES; CFDictionaryRef s = CGSessionCopyCurrentDictionary();
        if (s) { CFBooleanRef v = CFDictionaryGetValue(s, CFSTR("CGSSessionScreenIsLocked")); locked = v && CFBooleanGetValue(v);
                 v = CFDictionaryGetValue(s, CFSTR("kCGSSessionOnConsoleKey")); console = !v || CFBooleanGetValue(v); CFRelease(s); }
        NSString *cur = [NSString stringWithFormat:@"power=%@ screenAsleep=%d locked=%d console=%d session=%d | tbState=%ld dimStep=%ld harmony=%ld",
            power(), CGDisplayIsAsleep(CGMainDisplayID()), locked, console, s != NULL, (long)[c displayState], (long)[c getDimmingStep], (long)[c harmonyState]];
        if (![cur isEqual:last] || ++beat >= 600) { printf("%s %s%s\n", [[f stringFromDate:[NSDate date]] UTF8String], cur.UTF8String, [cur isEqual:last] ? " (heartbeat)" : ""); last = cur; beat = 0; }
    }});
    dispatch_resume(t); dispatch_main();
}}
