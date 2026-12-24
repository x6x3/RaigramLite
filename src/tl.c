#define TABLE
#include "tl.h"
#include <string.h>

#define VECTOR 0x1cb5c415u
#define DELETE_MESSAGES 0xa20db0e5u
#define DELETE_CHANNEL 0xc32d5b12u
enum { STR = 100, TRUTH = 101, BOXED = 102 };

struct walk { const uint8_t *buf; long len; int steps; };

uint32_t tl_u32(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }
int64_t tl_i64(const uint8_t *p) { int64_t v; memcpy(&v, p, 8); return v; }

static const struct ctor *look(uint32_t id) {
    long lo = 0, hi = (long)(sizeof(ctors) / sizeof(*ctors)) - 1;
    while (lo <= hi) {
        long mid = (lo + hi) / 2;
        if (ctors[mid].id == id) return ctors + mid;
        if (ctors[mid].id < id) lo = mid + 1; else hi = mid - 1;
    }
    return NULL;
}

long tl_string(const uint8_t *buf, long len, long pos, const uint8_t **out, long *size) {
    if (pos < 0 || pos + 4 > len) return -1;
    long n = buf[pos], head = 1;
    if (n == 255) return -1;
    if (n == 254) { n = buf[pos + 1] | buf[pos + 2] << 8 | (long)buf[pos + 3] << 16; head = 4; }
    long end = pos + ((head + n + 3) & ~3L);
    if (end > len) return -1;
    if (out) *out = buf + pos + head;
    if (size) *size = n;
    return end;
}

static long body(struct walk *w, long pos, const struct ctor *c, long *at, int depth);

static long one(struct walk *w, long pos, const struct field *f, int depth) {
    if (f->kind < STR) return pos + f->kind * 4L <= w->len ? pos + f->kind * 4L : -1;
    if (f->kind == STR) return tl_string(w->buf, w->len, pos, NULL, NULL);
    if (pos + 4 > w->len) return -1;
    const struct ctor *c = look(tl_u32(w->buf + pos));
    if (!c || c->type != f->type) return -1;
    return body(w, pos + 4, c, NULL, depth + 1);
}

static long body(struct walk *w, long pos, const struct ctor *c, long *at, int depth) {
    uint32_t flags[8];
    if (depth > 40 || ++w->steps > 400000) return -1;
    int seen = 0;
    const struct field *f = fields + c->first;
    for (int i = 0; i < c->count; i++, f++) {
        if (at) at[i] = -1;
        if (f->flag && !(flags[f->flag - 1] >> f->bit & 1)) continue;
        if (f->kind == TRUTH) continue;
        if (at) at[i] = pos;
        if (f->kind == 1 && f->type == 1) {
            if (pos + 4 > w->len || seen == 8) return -1;
            flags[seen++] = tl_u32(w->buf + pos);
        }
        if (f->vec) {
            if (f->vec == 1) {
                if (pos + 4 > w->len || tl_u32(w->buf + pos) != VECTOR) return -1;
                pos += 4;
            }
            if (pos + 4 > w->len) return -1;
            long n = tl_u32(w->buf + pos);
            pos += 4;
            if (n > (w->len - pos) / 4) return -1;
            while (n-- > 0) if ((pos = one(w, pos, f, depth)) < 0) return -1;
        } else if ((pos = one(w, pos, f, depth)) < 0) {
            return -1;
        }
    }
    return pos;
}

long tl_walk(const uint8_t *buf, long len, long pos) {
    if (pos < 0 || pos + 4 > len) return -1;
    const struct ctor *c = look(tl_u32(buf + pos));
    struct walk w = { buf, len, 0 };
    return c ? body(&w, pos + 4, c, NULL, 0) : -1;
}

void tl_scan(const uint8_t *buf, long len, found_fn fn, void *ctx) {
    long at[128], named[F_COUNT];
    for (long pos = 0; pos + 4 <= len; pos += 4) {
        const struct ctor *c = look(tl_u32(buf + pos));
        if (!c || !c->mark) continue;
        struct walk w = { buf, len, 0 };
        long end = body(&w, pos + 4, c, at, 0);
        if (end < 0) continue;
        const struct mark *m = marks + c->mark;
        for (int i = 0; i < F_COUNT; i++) named[i] = m->at[i] < 0 ? -1 : at[m->at[i]];
        struct found hit = { m->kind, pos, end, named };
        fn(buf, &hit, ctx);
    }
}

long tl_ids(const uint8_t *buf, long len, long pos, int64_t *channel, long *count) {
    if (pos + 4 > len) return -1;
    uint32_t id = tl_u32(buf + pos);
    if (id != DELETE_MESSAGES && id != DELETE_CHANNEL) return -1;
    long p = pos + 4;
    *channel = 0;
    if (id == DELETE_CHANNEL) {
        if (p + 8 > len) return -1;
        *channel = tl_i64(buf + p);
        p += 8;
    }
    if (p + 8 > len || tl_u32(buf + p) != VECTOR) return -1;
    long n = tl_u32(buf + p + 4);
    p += 8;
    if (n < 1 || n > (len - p) / 4 || p + n * 4 + 8 > len) return -1;
    if (tl_u32(buf + p + n * 4 + 4) != (uint32_t)n) return -1;
    *count = n;
    return p;
}
