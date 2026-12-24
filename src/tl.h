#include <stddef.h>
#include <stdint.h>

struct ctor { uint32_t id; uint16_t type, mark, first; uint8_t count; };
struct field { uint8_t kind, flag, bit, vec; uint16_t type; };
struct mark { uint8_t kind; int8_t at[20]; };
#include "tab.h"

enum { K_MESSAGE = 1, K_SERVICE, K_PHOTO, K_DOCUMENT, K_SHORT, K_SHORT_CHAT, K_USER, K_CHAT, K_CHANNEL };

struct found { int kind; long start, end; const long *at; };
typedef void (*found_fn)(const uint8_t *buf, const struct found *hit, void *ctx);

uint32_t tl_u32(const uint8_t *p);
int64_t tl_i64(const uint8_t *p);
long tl_string(const uint8_t *buf, long len, long pos, const uint8_t **out, long *size);
long tl_walk(const uint8_t *buf, long len, long pos);
void tl_scan(const uint8_t *buf, long len, found_fn fn, void *ctx);
long tl_ids(const uint8_t *buf, long len, long pos, int64_t *channel, long *count);
