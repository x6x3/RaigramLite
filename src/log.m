#import "lite.h"
#import <sqlite3.h>

@implementation Row
@end

static sqlite3 *db;

static dispatch_queue_t queue(void) {
    static dispatch_queue_t q;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        q = dispatch_queue_create("raigram.lite.log", dispatch_queue_attr_make_with_qos_class(NULL, QOS_CLASS_UTILITY, 0));
        dispatch_async(q, ^{
            if (sqlite3_open([dir(@"").path stringByAppendingPathComponent:@"log.db"].fileSystemRepresentation, &db)) { db = NULL; return; }
            sqlite3_exec(db, "pragma journal_mode=wal;"
                "create table if not exists msg(acc text,chan int,id int,place int,frm int,out int,date int,text text,kind text,gone int default 0,primary key(acc,chan,id));"
                "create index if not exists byGone on msg(gone) where gone>0;"
                "create table if not exists name(id integer primary key,name text);"
                "delete from msg where gone=0 and rowid<(select max(rowid) from msg)-200000;", NULL, NULL, NULL);
        });
    });
    return q;
}

static void bind(sqlite3_stmt *st, int at, id value) {
    if ([value isKindOfClass:NSString.class]) sqlite3_bind_text(st, at, [value UTF8String], -1, SQLITE_TRANSIENT);
    else sqlite3_bind_int64(st, at, [value longLongValue]);
}

static void run(const char *sql, NSArray<NSArray *> *rows) {
    sqlite3_stmt *st;
    if (!db || !rows.count || sqlite3_prepare_v2(db, sql, -1, &st, NULL)) return;
    sqlite3_exec(db, "begin", NULL, NULL, NULL);
    for (NSArray *row in rows) {
        for (int i = 0; i < (int)row.count; i++) bind(st, i + 1, row[i]);
        sqlite3_step(st);
        sqlite3_reset(st);
    }
    sqlite3_exec(db, "commit", NULL, NULL, NULL);
    sqlite3_finalize(st);
}

static int64_t channelOf(int64_t place) { return place < -1000000000000LL ? -1000000000000LL - place : 0; }

@implementation Log

+ (void)seen:(NSArray<NSDictionary *> *)messages names:(NSDictionary<NSNumber *, NSString *> *)names acc:(NSString *)acc {
    if (!messages.count && !names.count) return;
    dispatch_async(queue(), ^{
        NSMutableArray *rows = [NSMutableArray new], *people = [NSMutableArray new];
        for (NSDictionary *m in messages)
            [rows addObject:@[acc, @(channelOf([m[@"place"] longLongValue])), m[@"id"], m[@"place"], m[@"from"], m[@"out"], m[@"date"], m[@"text"], m[@"kind"]]];
        [names enumerateKeysAndObjectsUsingBlock:^(NSNumber *key, NSString *name, BOOL *stop) { [people addObject:@[key, name]]; }];
        run("insert into msg(acc,chan,id,place,frm,out,date,text,kind) values(?,?,?,?,?,?,?,?,?) "
            "on conflict do update set text=excluded.text,kind=excluded.kind where gone=0", rows);
        run("insert or replace into name values(?,?)", people);
    });
}

+ (void)gone:(NSArray<NSNumber *> *)ids channel:(int64_t)channel acc:(NSString *)acc {
    int64_t now = (int64_t)NSDate.date.timeIntervalSince1970;
    dispatch_async(queue(), ^{
        NSMutableArray *rows = [NSMutableArray new];
        for (NSNumber *one in ids) [rows addObject:@[@(now), acc, @(channel), one]];
        run("update msg set gone=? where acc=? and chan=? and id=? and gone=0", rows);
    });
}

+ (void)find:(NSString *)text done:(void (^)(NSArray<Row *> *))done {
    dispatch_async(queue(), ^{
        NSMutableArray *out = [NSMutableArray new];
        sqlite3_stmt *st;
        if (db && !sqlite3_prepare_v2(db, "select m.out,coalesce(f.name,''),coalesce(p.name,''),m.text,m.kind,m.date,m.gone,m.frm=m.place from msg m "
            "left join name f on f.id=m.frm left join name p on p.id=m.place where m.gone>0 and "
            "(?1='' or instr(lower(m.text),lower(?1)) or instr(lower(coalesce(f.name,'')),lower(?1)) or instr(lower(coalesce(p.name,'')),lower(?1))) "
            "order by m.gone desc,m.date desc limit 1000", -1, &st, NULL)) {
            bind(st, 1, text ?: @"");
            NSString *(^get)(int) = ^NSString *(int at) { const char *s = (const char *)sqlite3_column_text(st, at); return (s ? @(s) : nil) ?: @""; };
            while (sqlite3_step(st) == SQLITE_ROW) {
                Row *row = [Row new];
                NSString *from = get(1), *place = get(2), *body = get(3), *kind = get(4);
                row.who = sqlite3_column_int(st, 0) ? @"You" : from.length ? from : @"Unknown";
                row.place = sqlite3_column_int(st, 7) ? @"" : place;
                row.text = !kind.length ? body : body.length ? [NSString stringWithFormat:@"%@: %@", kind, body] : kind;
                row.sent = sqlite3_column_int64(st, 5);
                row.gone = sqlite3_column_int64(st, 6);
                [out addObject:row];
            }
            sqlite3_finalize(st);
        }
        dispatch_async(dispatch_get_main_queue(), ^{ done(out); });
    });
}

+ (void)clear:(dispatch_block_t)done {
    dispatch_async(queue(), ^{
        if (db) sqlite3_exec(db, "delete from msg;delete from name;", NULL, NULL, NULL);
        if (db) sqlite3_exec(db, "vacuum;", NULL, NULL, NULL);
        dispatch_async(dispatch_get_main_queue(), done);
    });
}

@end
