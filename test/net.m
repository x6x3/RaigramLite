#import "../src/lite.h"
#import <objc/runtime.h>
#define CHECK(x) do { total++; if (!(x)) { failed++; printf("FAILED line %d: %s\n", __LINE__, #x); } } while (0)
static int total, failed;
@interface MTRequestResponseInfo : NSObject @property double duration; @end
@implementation MTRequestResponseInfo
- (instancetype)initWithNetworkType:(int32_t)n timestamp:(double)t duration:(double)d { if ((self = [super init])) _duration = d; return self; }
@end
@interface MTQueue : NSObject @end
@implementation MTQueue
- (void)dispatchOnQueue:(dispatch_block_t)b { dispatch_async(dispatch_get_main_queue(), b); }
@end
@interface MTNetworkUsageCalculationInfo : NSObject @property (strong) NSString *filePath; @end
@implementation MTNetworkUsageCalculationInfo @end
@interface MTProto : NSObject { @public MTNetworkUsageCalculationInfo *_usageCalculationInfo; } @end
@implementation MTProto @end
__attribute__((objc_runtime_name("_TtC12TelegramCore13Serialization"))) @interface Ser : NSObject @end
@implementation Ser - (id)parseMessage:(NSData *)d { return d; } @end
@interface MTContext : NSObject @property (strong) Ser *serialization; @end
@implementation MTContext @end
@interface MTRequest : NSObject
@property (strong) NSData *payload; @property (strong) id metadata, shortMetadata; @property (copy) id (^responseParser)(NSData *);
@property (copy) void (^completed)(id, id, id);
- (void)setPayload:(NSData *)p metadata:(id)m shortMetadata:(id)s responseParser:(id (^)(NSData *))r;
@end
@implementation MTRequest
- (void)setPayload:(NSData *)p metadata:(id)m shortMetadata:(id)s responseParser:(id (^)(NSData *))r { _payload = p; _responseParser = [r copy]; }
@end
@interface MTRequestMessageService : NSObject { @public MTContext *_context; __weak MTProto *_mtProto; MTQueue *_queue; int sent; } @end
@implementation MTRequestMessageService - (void)addRequest:(MTRequest *)r { sent++; } @end

static NSData *words(int n, ...) { va_list a; va_start(a, n); NSMutableData *d = [NSMutableData new]; while (n--) { uint32_t w = va_arg(a, uint32_t); [d appendBytes:&w length:4]; } va_end(a); return d; }
static void spin(double t) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:t]]; }
static NSData *text(NSString *s) { NSMutableData *d = [NSMutableData new]; NSData *u = [s dataUsingEncoding:4]; uint8_t n = u.length; [d appendBytes:&n length:1]; [d appendData:u]; while (d.length % 4) [d appendBytes:"" length:1]; return d; }
static NSData *shortMessage(int id, int64_t user, NSString *s) { NSMutableData *d = [words(3, 0x313bc7f8, 0, id) mutableCopy]; [d appendBytes:&user length:8]; [d appendData:text(s)]; [d appendData:words(3, 10, 1, 1766570000)]; return d; }
static NSArray<Row *> *find(NSString *t) { __block NSArray *o; [Log find:t done:^(NSArray *r) { o = r; }]; while (!o) spin(0.01); return o; }

int main(void) { @autoreleasepool {
    for (int i = 0; i < OptCount; i++) opts[i] = NO;
    netStart(); netStart();
    MTProto *proto = [MTProto new]; proto->_usageCalculationInfo = [MTNetworkUsageCalculationInfo new];
    proto->_usageCalculationInfo.filePath = @"/x/telegram-data/account-123456/network-stats";
    MTRequestMessageService *s = [MTRequestMessageService new]; s->_mtProto = proto; s->_queue = [MTQueue new]; s->_context = [MTContext new]; s->_context.serialization = [Ser new];
    __block id got; __block int done = 0;
    MTRequest *(^send)(NSData *) = ^(NSData *p) { MTRequest *r = [MTRequest new]; got = nil; [r setPayload:p metadata:nil shortMetadata:nil responseParser:^id(NSData *d) { return d; }];
        r.completed = ^(id x, id i, id e) { got = x; done += [i duration] == 0.05; }; [s addRequest:r]; spin(0.02); return r; };
    uint32_t f[] = { 0x0e306d3a, 0xcc104937, 0xf731a9f4, 0x7f4b690a, 0xba4a3b5b, 0x36a73f77, 0xeab5dc38, 0x58943ee2, 0x791451ed, 0xa556dac8, 0xb2028afb };
    int o[] = { OptSeen, OptSeen, OptSeen, OptSeen, OptSeen, OptHeard, OptHeard, OptTyping, OptTyping, OptStories, OptStories };
    for (int i = 0; i < 11; i++) {
        s->sent = done = 0; opts[OptGhost] = opts[o[i]] = NO; send(words(3, f[i], 1, 2)); CHECK(s->sent == 1 && done == 0);
        opts[o[i]] = YES; send(words(3, f[i], 1, 2)); CHECK(s->sent == 2 && done == 0);
        opts[OptGhost] = YES; send(words(3, f[i], 1, 2)); CHECK(s->sent == 2 && done == 1 && [got length] >= 4); opts[o[i]] = NO;
        send(words(3, f[i], 1, 2)); CHECK(s->sent == 3);
    }
    opts[OptTyping] = opts[OptOnline] = YES; s->sent = 0;
    send(words(3, 0x58943ee2, 0, 0xd92c2285)); CHECK(s->sent == 1);
    MTRequest *r = send(words(2, 0x6628562c, 0xbc799737)); CHECK([r.payload isEqual:words(2, 0x6628562c, 0x997275b5)]);
    opts[OptGhost] = NO; r = send(words(2, 0x6628562c, 0xbc799737)); CHECK([r.payload isEqual:words(2, 0x6628562c, 0xbc799737)]);
    send(words(2, 0x11111111, 5)); CHECK(s->sent == 4);

    opts[OptDeleted] = opts[OptVanish] = YES;
    [s->_context.serialization parseMessage:shortMessage(77, 4242, @"see you at 8")];
    [s->_context.serialization parseMessage:shortMessage(78, 4242, @"still here")];
    NSData *del = words(6, 0xa20db0e5, 0x1cb5c415, 1, 77, 11, 1), *out = [s->_context.serialization parseMessage:del];
    CHECK([out isEqual:words(6, 0xa20db0e5, 0x1cb5c415, 1, 0, 11, 1)]);
    NSArray<Row *> *rows = find(@""); CHECK(rows.count == 1 && [rows[0].text isEqual:@"see you at 8"] && rows[0].gone > 0);
    CHECK(find(@"YOU AT").count == 1 && find(@"nothing").count == 0);
    MTContext *other = [MTContext new]; other.serialization = [Ser new];
    MTProto *two = [MTProto new]; two->_usageCalculationInfo = [MTNetworkUsageCalculationInfo new]; two->_usageCalculationInfo.filePath = @"/x/account-999/network-stats";
    MTRequestMessageService *s2 = [MTRequestMessageService new]; s2->_context = other; s2->_mtProto = two; s2->_queue = [MTQueue new]; [s2 addRequest:r];
    [other.serialization parseMessage:words(6, 0xa20db0e5, 0x1cb5c415, 1, 78, 11, 1)]; CHECK(find(@"").count == 1);
    MTRequest *diff = send(words(2, 0x19c2f763, 1)); out = diff.responseParser(words(6, 0xa20db0e5, 0x1cb5c415, 1, 78, 11, 1)); CHECK([out isEqual:words(6, 0xa20db0e5, 0x1cb5c415, 1, 0, 11, 1)]);
    CHECK(find(@"").count == 2);
    [s->_context.serialization parseMessage:shortMessage(77, 4242, @"overwritten")]; CHECK(find(@"overwritten").count == 0);
    MTRequest *file = send(words(2, 0xbe5335be, 1)); CHECK([file.responseParser(del) isEqual:del]);
    __block BOOL cleared = NO; [Log clear:^{ cleared = YES; }]; while (!cleared) spin(0.01); CHECK(find(@"").count == 0);
    printf("net: %d checks, %d failed\n", total, failed); return failed; } }
