// tbctl state|on|off|dim <step> : one-shot Touch Bar control for testing.
#import <Foundation/Foundation.h>
#import <dlfcn.h>
@interface DFRBrightnessClient : NSObject
- (BOOL)initializeHID; - (NSInteger)displayState; - (NSInteger)getDimmingStep; - (NSInteger)harmonyState;
- (BOOL)turnOn; - (BOOL)turnOff; - (BOOL)dimToStep:(NSInteger)s withPeriod:(float)p;
@end
int main(int argc, const char **argv) { @autoreleasepool {
    dlopen("/System/Library/PrivateFrameworks/DFRBrightness.framework/DFRBrightness", RTLD_NOW);
    DFRBrightnessClient *c = [[NSClassFromString(@"DFRBrightnessClient") alloc] init]; [c initializeHID];
    NSString *cmd = argc > 1 ? @(argv[1]) : @"state"; BOOL ok = YES;
    if ([cmd isEqual:@"on"]) ok = [c turnOn]; else if ([cmd isEqual:@"off"]) ok = [c turnOff];
    else if ([cmd isEqual:@"dim"] && argc > 2) ok = [c dimToStep:atoi(argv[2]) withPeriod:0.0f];
    printf("%s ok=%d -> tbState=%ld dimStep=%ld harmony=%ld\n", cmd.UTF8String, ok, (long)[c displayState], (long)[c getDimmingStep], (long)[c harmonyState]);
    return ok ? 0 : 1;
}}
