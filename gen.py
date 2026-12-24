#!/usr/bin/env python3
"""Turns Telegram's schema files into src/tab.h, the table the message reader walks."""
import re, sys, os
base = {'int': 1, '#': 1, 'long': 2, 'double': 2, 'int128': 4, 'int256': 8}
STR, TRUE, BOXED = 100, 101, 102
line = re.compile(r'^([A-Za-z0-9_.]+)#([0-9a-f]+) (.*?)\s*= ([A-Za-z0-9_.<> %]+);$')
ctors, types = {}, {}

def tid(name):
    return types.setdefault(name, len(types) + 2)

def field(raw, flags):
    name, kind = raw.split(':', 1)
    flag, bit = 0, 0
    m = re.match(r'(\w+)\.(\d+)\?(.*)', kind)
    if m:
        flag, bit, kind = flags[m[1]] + 1, int(m[2]), m[3]
    vec = 0
    m = re.match(r'([Vv])ector<%?(.*)>$', kind)
    if m:
        vec, kind = (1 if m[1] == 'V' else 2), m[2]
        if 'ector<' in kind:
            raise ValueError(kind)
    if kind == '#':
        flags[name] = len(flags)
    if kind in base:
        return name, base[kind], flag, bit, vec, 1 if kind == '#' else 0
    if kind in ('string', 'bytes'):
        return name, STR, flag, bit, vec, 0
    if kind == 'true':
        return name, TRUE, flag, bit, vec, 0
    if '!' in kind or not re.fullmatch(r'[A-Za-z0-9_.]+', kind):
        raise ValueError(kind)
    if kind.split('.')[-1][0].islower():
        raise ValueError(kind)
    return name, BOXED, flag, bit, vec, tid(kind)

skipped = 0
for path in sys.argv[1:]:
    for text in open(path):
        text = text.strip()
        if text.startswith('---functions'):
            break
        m = line.match(text)
        if not m or '{' in text or m[1] in ('vector', 'true', 'null'):
            continue
        cid = int(m[2], 16)
        if cid in ctors:
            continue
        flags = {}
        try:
            fields = [field(f, flags) for f in m[3].split()]
        except (ValueError, KeyError):
            skipped += 1
            continue
        ctors[cid] = (m[1], fields, tid(m[4]))

want = ['flags', 'id', 'from_id', 'user_id', 'chat_id', 'peer_id', 'message', 'date', 'media', 'ttl_period', 'ttl_seconds',
        'photo', 'document', 'first_name', 'last_name', 'title', 'action']
kinds = {'message': 1, 'messageService': 2, 'messageMediaPhoto': 3, 'messageMediaDocument': 4, 'updateShortMessage': 5,
         'updateShortChatMessage': 6, 'user': 7, 'chat': 8, 'chatForbidden': 8, 'channel': 9, 'channelForbidden': 9}
rows, flat, marks = [], [], []
for cid in sorted(ctors):
    name, fields, typ = ctors[cid]
    mark = 0
    if name in kinds:
        names = [f[0] for f in fields]
        marks.append((kinds[name], [names.index(w) if w in names else -1 for w in want]))
        mark = len(marks)
    rows.append((cid, typ, mark, len(flat), len(fields)))
    flat += fields
assert len(flat) < 65536 and max(r[4] for r in rows) <= 128
out = ['enum { ' + ', '.join('F_' + w for w in want) + ', F_COUNT };', '#ifdef TABLE',
       'static const struct ctor ctors[] = {'] + ['{0x%08xu,%d,%d,%d,%d},' % r for r in rows] + ['};',
       'static const struct field fields[] = {'] + ['{%d,%d,%d,%d,%d},' % (f[1], f[2], f[3], f[4], f[5]) for f in flat] + ['};',
       'static const struct mark marks[] = {{0,{0}},'] + ['{%d,{%s}},' % (k, ','.join(map(str, v))) for k, v in marks] + ['};', '#endif']
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'src/tab.h'), 'w').write('\n'.join(out) + '\n')
print(len(rows), 'constructors,', len(flat), 'fields,', len(marks), 'marked,', skipped, 'skipped')
