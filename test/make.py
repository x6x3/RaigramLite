import os, random, struct, sys
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, '../gen.py')).read().split('\nwant = ')[0]
ns = {}
keep, sys.argv = sys.argv, sys.argv[:3]
exec(compile(src, 'gen', 'exec'), ns)
sys.argv = keep
ctors = ns['ctors']
by = {}
for cid, (name, fields, typ) in ctors.items():
    by.setdefault(typ, []).append(cid)
main = {}
for cid, (name, fields, typ) in ctors.items():
    main.setdefault(name, cid)
names = {v: k for k, v in ns['types'].items()}
R = random.Random(int(os.environ.get('SEED', '7')))
TTL = {('messageMediaPhoto', 'ttl_seconds'): 'photo', ('messageMediaDocument', 'ttl_seconds'): 'document',
       ('message', 'ttl_period'): 0, ('messageService', 'ttl_period'): 0, ('updateShortMessage', 'ttl_period'): 0, ('updateShortChatMessage', 'ttl_period'): 0}
def text(b):
    n = len(b)
    h = bytes([n]) if n < 254 else b'\xfe' + struct.pack('<I', n)[:3]
    b = h + b
    return b + b'\0' * (-len(b) % 4)
def cost(cid, seen=()):
    return sum(1 for f in ctors[cid][1] if f[1] == 102 and not f[2])
def make(cid, depth, force={}):
    """Returns (as sent, as expected)."""
    name, fields, typ = ctors[cid]
    bits = {}
    for f in fields:
        if f[2] and (f[0] in force or R.random() < (0.35 if depth < 4 else 0.05)) and force.get(f[0], 1) is not None:
            bits[f[2] - 1] = bits.get(f[2] - 1, 0) | 1 << f[3]
    present = lambda f: not f[2] or bits.get(f[2] - 1, 0) >> f[3] & 1
    a = b = struct.pack('<I', cid)
    n = 0
    drop = {}
    have = {f[0] for f in fields if present(f)}
    for f in fields:
        need = TTL.get((name, f[0]))
        if need is not None and present(f) and (need == 0 or need in have):
            drop[f[2] - 1] = drop.get(f[2] - 1, 0) | 1 << f[3]
    for f in fields:
        if f[1] == 1 and f[5] == 1:
            a += struct.pack('<I', bits.get(n, 0)); b += struct.pack('<I', bits.get(n, 0) & ~drop.get(n, 0)); n += 1
            continue
        if not present(f) or f[1] == 101:
            continue
        gone = f[2] and drop.get(f[2] - 1, 0) >> f[3] & 1 and (name, f[0]) in TTL
        count = R.randrange(0, 3 if depth < 4 else 1) if f[4] else 1
        x = y = b''
        if f[4] == 1: x = y = struct.pack('<I', 0x1cb5c415)
        if f[4]: x += struct.pack('<I', count); y += struct.pack('<I', count)
        for _ in range(count):
            if f[0] in force and force[f[0]] not in (1, None): p = q = force[f[0]]
            elif f[1] < 100: p = q = R.randbytes(f[1] * 4)
            elif f[1] == 100: p = q = text(R.choice([b'', 'héllo سلام'.encode(), R.randbytes(R.randrange(0, 600))]))
            else:
                options = by.get(f[5]) or []
                if not options: raise LookupError
                if depth > 3: options = sorted(options, key=cost)[:2]
                p, q = make(R.choice(options), depth + 1)
            x += p; y += q
        a += x
        if not gone: b += y
    return a, b
i32 = lambda v: struct.pack('<i', v)
i64 = lambda v: struct.pack('<q', v)
V = struct.pack('<I', 0x1cb5c415)
def delete(ids, channel=None):
    head = struct.pack('<I', 0xa20db0e5 if channel is None else 0xc32d5b12) + (b'' if channel is None else i64(channel)) + V + i32(len(ids))
    tail = i32(900) + i32(len(ids))
    return head + b''.join(map(i32, ids)) + tail, head + bytes(4 * len(ids)) + tail
out = open(sys.argv[3], 'wb')
total = 0
def emit(a, b):
    global total
    out.write(struct.pack('<II', len(a), len(b)) + a + b); total += 1
while total < 6000:
    parts = []
    for _ in range(R.randrange(1, 4)):
        kind = R.choice(['message', 'message', 'messageService', 'messageMediaPhoto', 'messageMediaDocument', 'updateShortMessage', 'updateShortChatMessage', 'user', 'channel', 'chat', 'del', 'delc', 'junk'])
        if kind == 'del': parts.append(delete([R.randrange(1, 9999) for _ in range(R.randrange(1, 6))]))
        elif kind == 'delc': parts.append(delete([R.randrange(1, 9999)], R.randrange(1, 1 << 40)))
        elif kind == 'junk': j = R.randbytes(4 * R.randrange(1, 40)); parts.append((j, j))
        else:
            try: parts.append(make(R.choice([c for c in ctors if ctors[c][0] == kind]), 0))
            except (LookupError, RecursionError): continue
    if parts and sum(len(p[0]) for p in parts) < 400000: emit(b''.join(p[0] for p in parts), b''.join(p[1] for p in parts))
out.close()
print(total, 'cases')
