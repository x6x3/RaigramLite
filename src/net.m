#import "lite.h"
#import <objc/message.h>
#import <objc/runtime.h>

#define TRUE_ID 0x997275b5u
#define VECTOR_ID 0x1cb5c415u
#define AFFECTED_ID 0x84d19185u
#define UPDATE_STATUS 0x6628562cu
#define SPEAKING 0xd92c2285u

typedef id (^Parser)(NSData *);
typedef void (^Completed)(id result, id info, id error);

@interface Box : NSObject
@property (atomic, copy) NSString *acc;
@end
@implementation Box
@end

static char boxKey, accKey;
static IMP oldSet, oldAdd, oldParse;

static uint32_t word(NSData *data, NSUInteger at) {
    uint32_t v = 0;
    if (data.length >= at + 4) [data getBytes:&v range:NSMakeRange(at, 4)];
    return v;
}

static BOOL has(NSData *data, uint32_t id) {
    for (NSUInteger at = 4; at + 4 <= data.length; at += 4) if (word(data, at) == id) return YES;
    return NO;
}

static NSData *answer(NSData *payload) {
    static const uint32_t yes[] = { TRUE_ID }, none[] = { VECTOR_ID, 0 }, affected[] = { AFFECTED_ID, 0, 0 };
    #define GIVE(x) [NSData dataWithBytes:x length:sizeof(x)]
    switch (word(payload, 0)) {
        case 0x0e306d3a: return ghost(OptSeen) ? GIVE(affected) : nil;
        case 0xcc104937: case 0xf731a9f4: case 0x7f4b690a: case 0xba4a3b5b: return ghost(OptSeen) ? GIVE(yes) : nil;
        case 0x36a73f77: return ghost(OptHeard) ? GIVE(affected) : nil;
        case 0xeab5dc38: return ghost(OptHeard) ? GIVE(yes) : nil;
        case 0x58943ee2: return ghost(OptTyping) && !has(payload, SPEAKING) ? GIVE(yes) : nil;
        case 0x791451ed: return ghost(OptTyping) ? GIVE(yes) : nil;
        case 0xa556dac8: return ghost(OptStories) ? GIVE(none) : nil;
        case 0xb2028afb: return ghost(OptStories) ? GIVE(yes) : nil;
        default: return nil;
    }
}

static id member(id obj, const char *name) {
    Ivar var = obj ? class_getInstanceVariable([obj class], name) : NULL;
    const char *type = var ? ivar_getTypeEncoding(var) : NULL;
    return type && type[0] == '@' ? object_getIvar(obj, var) : nil;
}

static id call(id obj, SEL sel) {
    return [obj respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(obj, sel) : nil;
}

static id info(void) {
    Class cls = objc_getClass("MTRequestResponseInfo");
    SEL sel = NSSelectorFromString(@"initWithNetworkType:timestamp:duration:");
    if (![cls instancesRespondToSelector:sel]) return nil;
    return ((id (*)(id, SEL, int32_t, double, double))objc_msgSend)([cls alloc], sel, 0, NSDate.date.timeIntervalSince1970, 0.05);
}

static NSString *account(id service) {
    NSString *path = call(member(member(service, "_mtProto"), "_usageCalculationInfo"), @selector(filePath));
    if (![path isKindOfClass:NSString.class]) return nil;
    NSRange at = [path rangeOfString:@"account-[0-9]+" options:NSRegularExpressionSearch];
    return at.location == NSNotFound ? nil : [path substringWithRange:at];
}

static void setPayload(id self, SEL cmd, NSData *payload, id metadata, id brief, Parser parser) {
    uint32_t id0 = word(payload, 0);
    if (id0 == UPDATE_STATUS && ghost(OptOnline)) {
        uint32_t offline[] = { UPDATE_STATUS, TRUE_ID };
        payload = [NSData dataWithBytes:offline length:sizeof(offline)];
    }
    Box *box = [Box new];
    objc_setAssociatedObject(self, &boxKey, box, OBJC_ASSOCIATION_RETAIN);
    Parser next = parser && ![@[@0xbe5335beu, @0x395f69dau] containsObject:@(id0)] ? ^id(NSData *data) {
        return parser(fix(data, box.acc ?: @""));
    } : parser;
    ((void (*)(id, SEL, id, id, id, id))oldSet)(self, cmd, payload, metadata, brief, next);
}

static void addRequest(id self, SEL cmd, id request) {
    NSString *acc = account(self);
    if (acc) {
        ((Box *)objc_getAssociatedObject(request, &boxKey)).acc = acc;
        id serialization = call(member(self, "_context"), @selector(serialization));
        if (serialization) objc_setAssociatedObject(serialization, &accKey, acc, OBJC_ASSOCIATION_COPY);
    }
    NSData *reply = answer(call(request, @selector(payload)));
    Parser parser = reply ? call(request, @selector(responseParser)) : nil;
    if (!parser) {
        ((void (*)(id, SEL, id))oldAdd)(self, cmd, request);
        return;
    }
    dispatch_block_t finish = ^{
        Completed completed = call(request, @selector(completed));
        id result = parser(reply);
        if (completed && result) completed(result, info(), nil);
    };
    id queue = member(self, "_queue");
    SEL async = @selector(dispatchOnQueue:);
    if ([queue respondsToSelector:async]) ((void (*)(id, SEL, id))objc_msgSend)(queue, async, finish);
    else dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), finish);
}

static id parseMessage(id self, SEL cmd, NSData *data) {
    return ((id (*)(id, SEL, id))oldParse)(self, cmd, fix(data, objc_getAssociatedObject(self, &accKey) ?: @""));
}

void netStart(void) {
    Class request = objc_getClass("MTRequest"), service = objc_getClass("MTRequestMessageService");
    Class serialization = objc_getClass("_TtC12TelegramCore13Serialization");
    if (!oldSet && request) swap(request, NSSelectorFromString(@"setPayload:metadata:shortMetadata:responseParser:"), (IMP)setPayload, &oldSet);
    if (!oldAdd && service) swap(service, NSSelectorFromString(@"addRequest:"), (IMP)addRequest, &oldAdd);
    if (!oldParse && serialization) swap(serialization, NSSelectorFromString(@"parseMessage:"), (IMP)parseMessage, &oldParse);
}
