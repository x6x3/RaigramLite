#import "lite.h"
#import <objc/runtime.h>

BOOL opts[OptCount];
static NSString *const names[OptCount] = { @"ghost", @"online", @"typing", @"seen", @"heard", @"stories", @"deleted", @"vanish", @"veilMenu", @"veilChats", @"record", @"accounts", @"button" };
static const BOOL first[OptCount] = { NO, YES, YES, YES, YES, YES, YES, YES, YES, NO, NO, YES, YES };

static NSUserDefaults *store(void) {
    static NSUserDefaults *one;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ one = [[NSUserDefaults alloc] initWithSuiteName:@"com.x6x3.raigramlite"]; });
    return one;
}

void optLoad(void) {
    for (int i = 0; i < OptCount; i++) {
        id value = [store() objectForKey:names[i]];
        opts[i] = value ? [value boolValue] : first[i];
    }
}

void optSet(Opt opt, BOOL on) {
    opts[opt] = on;
    [store() setBool:on forKey:names[opt]];
}

BOOL ghost(Opt opt) { return opts[OptGhost] && opts[opt]; }

NSURL *dir(NSString *name) {
    NSURL *base = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *out = [base URLByAppendingPathComponent:[@"RaigramLite" stringByAppendingPathComponent:name] isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:out withIntermediateDirectories:YES attributes:nil error:nil];
    return out;
}

void swap(Class cls, SEL sel, IMP imp, IMP *old) {
    Method method = class_getInstanceMethod(cls, sel);
    if (!method) return;
    *old = method_getImplementation(method);
    if (!class_addMethod(cls, sel, imp, method_getTypeEncoding(method))) *old = method_setImplementation(method, imp);
}
