#import "lite.h"
#import "tl.h"

#define PEER_USER 0x59511722u
#define PEER_CHAT 0x36c6019au
#define PEER_CHANNEL 0xa2a5371eu

struct pass { BOOL vanish, log; void *cuts, *flags, *messages, *names; };

static int64_t chatKey(int64_t chat) { return -chat; }
static int64_t channelKey(int64_t channel) { return -1000000000000LL - channel; }

static NSString *str(const uint8_t *buf, long at, long end) {
    const uint8_t *out;
    long size;
    if (at < 0 || tl_string(buf, end, at, &out, &size) < 0) return @"";
    return [[NSString alloc] initWithBytes:out length:size encoding:NSUTF8StringEncoding] ?: @"";
}

static int64_t peer(const uint8_t *buf, long at) {
    if (at < 0) return 0;
    int64_t value = tl_i64(buf + at + 4);
    switch (tl_u32(buf + at)) {
        case PEER_USER: return value;
        case PEER_CHAT: return chatKey(value);
        case PEER_CHANNEL: return channelKey(value);
        default: return 0;
    }
}

static void cut(struct pass *p, const struct found *hit, long at, uint32_t bit) {
    if (at < 0) return;
    [(__bridge NSMutableIndexSet *)p->cuts addIndex:at];
    NSMutableDictionary *flags = (__bridge NSMutableDictionary *)p->flags;
    NSNumber *key = @(hit->at[F_flags]);
    flags[key] = @([flags[key] unsignedIntValue] | 1u << bit);
}

static NSString *kind(const uint8_t *buf, long at) {
    if (at < 0) return @"";
    switch (tl_u32(buf + at)) {
        case 0x695150d7: case 0xe216eb63: return @"Photo";
        case 0x52d8ccd9: {
            uint32_t flags = tl_u32(buf + at + 4);
            if (flags & 1 << 8) return @"Voice message";
            if (flags & 1 << 7) return @"Video message";
            if (flags & 1 << 6) return @"Video";
            return @"File";
        }
        case 0x3ded6320: case 0xddf10c3b: return @"";
        default: return @"Attachment";
    }
}

static void seen(const uint8_t *buf, const struct found *hit, void *ctx) {
    struct pass *p = ctx;
    const long *at = hit->at;
    if (p->vanish) {
        if (hit->kind == K_PHOTO && at[F_photo] >= 0) cut(p, hit, at[F_ttl_seconds], 2);
        if (hit->kind == K_DOCUMENT && at[F_document] >= 0) cut(p, hit, at[F_ttl_seconds], 2);
        if (hit->kind == K_MESSAGE || hit->kind == K_SERVICE || hit->kind == K_SHORT || hit->kind == K_SHORT_CHAT) cut(p, hit, at[F_ttl_period], 25);
    }
    if (!p->log) return;
    NSMutableDictionary *names = (__bridge NSMutableDictionary *)p->names;
    uint32_t flags = at[F_flags] < 0 ? 0 : tl_u32(buf + at[F_flags]);
    switch (hit->kind) {
        case K_USER: {
            NSString *first = str(buf, at[F_first_name], hit->end), *last = str(buf, at[F_last_name], hit->end);
            NSString *name = first.length && last.length ? [NSString stringWithFormat:@"%@ %@", first, last] : first.length ? first : last;
            if (name.length) names[@(tl_i64(buf + at[F_id]))] = name;
            return;
        }
        case K_CHAT: names[@(chatKey(tl_i64(buf + at[F_id])))] = str(buf, at[F_title], hit->end); return;
        case K_CHANNEL: names[@(channelKey(tl_i64(buf + at[F_id])))] = str(buf, at[F_title], hit->end); return;
        case K_MESSAGE: case K_SHORT: case K_SHORT_CHAT: break;
        default: return;
    }
    if (flags & 1 << 14) return;
    BOOL out = flags >> 1 & 1;
    int64_t place, from;
    if (hit->kind == K_SHORT) {
        place = tl_i64(buf + at[F_user_id]);
        from = out ? 0 : place;
    } else if (hit->kind == K_SHORT_CHAT) {
        place = chatKey(tl_i64(buf + at[F_chat_id]));
        from = tl_i64(buf + at[F_from_id]);
    } else {
        place = peer(buf, at[F_peer_id]);
        from = at[F_from_id] < 0 ? (out ? 0 : place) : peer(buf, at[F_from_id]);
    }
    [(__bridge NSMutableArray *)p->messages addObject:@{
        @"id": @((int32_t)tl_u32(buf + at[F_id])), @"place": @(place), @"from": @(from), @"out": @(out),
        @"date": @(tl_u32(buf + at[F_date])), @"text": str(buf, at[F_message], hit->end), @"kind": kind(buf, at[F_media]),
    }];
}

NSData *fix(NSData *data, NSString *acc) {
    BOOL keep = opts[OptDeleted], vanish = opts[OptVanish];
    if ((!keep && !vanish) || ![data isKindOfClass:NSData.class] || data.length < 8) return data;
    const uint8_t *buf = data.bytes;
    long len = data.length;
    NSMutableIndexSet *cuts = [NSMutableIndexSet new];
    NSMutableDictionary *flags = [NSMutableDictionary new], *names = [NSMutableDictionary new];
    NSMutableArray *messages = [NSMutableArray new];
    struct pass p = { vanish, keep, (__bridge void *)cuts, (__bridge void *)flags, (__bridge void *)messages, (__bridge void *)names };
    tl_scan(buf, len, seen, &p);
    if (keep) [Log seen:messages names:names acc:acc];

    NSMutableData *out = nil;
    for (long pos = 0; keep && pos + 24 <= len; pos += 4) {
        int64_t channel;
        long count, ids = tl_ids(buf, len, pos, &channel, &count);
        if (ids < 0) continue;
        NSMutableArray *gone = [NSMutableArray new];
        for (long i = 0; i < count; i++) [gone addObject:@((int32_t)tl_u32(buf + ids + i * 4))];
        [Log gone:gone channel:channel acc:acc];
        if (!out) out = [data mutableCopy];
        memset((uint8_t *)out.mutableBytes + ids, 0, count * 4);
        pos = ids + count * 4 + 4;
    }
    if (!cuts.count) return out ?: data;
    if (!out) out = [data mutableCopy];
    uint8_t *raw = out.mutableBytes;
    [flags enumerateKeysAndObjectsUsingBlock:^(NSNumber *at, NSNumber *bits, BOOL *stop) {
        uint32_t value = tl_u32(raw + at.longValue) & ~bits.unsignedIntValue;
        memcpy(raw + at.longValue, &value, 4);
    }];
    [cuts enumerateIndexesWithOptions:NSEnumerationReverse usingBlock:^(NSUInteger at, BOOL *stop) {
        [out replaceBytesInRange:NSMakeRange(at, 4) withBytes:NULL length:0];
    }];
    return out;
}
