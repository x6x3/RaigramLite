#import "../src/lite.h"
#import "../src/tl.h"
#import "../src/opt.m"
static int goneCount, seenCount;
@implementation Row @end
@implementation Log
+ (void)seen:(NSArray *)m names:(NSDictionary *)n acc:(NSString *)a { seenCount += m.count; }
+ (void)gone:(NSArray *)i channel:(int64_t)c acc:(NSString *)a { goneCount += i.count; }
+ (void)find:(NSString *)t done:(void (^)(NSArray<Row *> *))d {}
+ (void)clear:(dispatch_block_t)d {}
@end
int main(int argc, char **argv) {
    @autoreleasepool {
        opts[OptDeleted] = opts[OptVanish] = YES;
        NSData *all = [NSData dataWithContentsOfFile:@(argv[1])];
        const uint8_t *p = all.bytes, *end = p + all.length;
        int ok = 0, bad = 0, changed = 0;
        double took = 0, bytes = 0;
        while (p < end) {
            @autoreleasepool {
                uint32_t a = tl_u32(p), b = tl_u32(p + 4);
                NSData *in = [NSData dataWithBytes:p + 8 length:a], *want = [NSData dataWithBytes:p + 8 + a length:b];
                CFAbsoluteTime t = CFAbsoluteTimeGetCurrent();
                NSData *got = fix(in, @"");
                took += CFAbsoluteTimeGetCurrent() - t; bytes += a;
                changed += ![in isEqual:want];
                if ([got isEqual:want]) ok++; else if (bad++ < 5) printf("case %d differs: in %u want %u got %lu\n", ok + bad, a, b, got.length);
                for (int k = 0; k < 2; k++) {
                    NSUInteger cutAt = arc4random_uniform(a) & ~3u;
                    fix([in subdataWithRange:NSMakeRange(0, cutAt)], @"");
                    NSMutableData *noise = [in mutableCopy];
                    ((uint8_t *)noise.mutableBytes)[arc4random_uniform(a)] ^= 1 << arc4random_uniform(8);
                    fix(noise, @"");
                }
                p += 8 + a + b;
            }
        }
        printf("ok %d, bad %d, changed %d, seen %d, gone %d, %.1f MB/s\n", ok, bad, changed, seenCount, goneCount, bytes / took / 1e6);
        opts[OptDeleted] = opts[OptVanish] = NO;
        NSData *same = [NSData dataWithBytes:all.bytes length:4096];
        printf("off leaves data alone: %d\n", fix(same, @"") == same);
        return bad != 0;
    }
}
