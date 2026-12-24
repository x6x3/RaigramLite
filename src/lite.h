#import <Foundation/Foundation.h>

typedef NS_ENUM(int, Opt) {
    OptGhost, OptOnline, OptTyping, OptSeen, OptHeard, OptStories,
    OptDeleted, OptVanish, OptVeilMenu, OptVeilChats, OptRecord, OptAccounts, OptButton, OptCount
};

extern BOOL opts[OptCount];
void optLoad(void);
void optSet(Opt opt, BOOL on);
BOOL ghost(Opt opt);

NSURL *dir(NSString *name);
void swap(Class cls, SEL sel, IMP imp, IMP *old);

NSData *fix(NSData *data, NSString *acc);

@interface Row : NSObject
@property (nonatomic, copy) NSString *who, *place, *text;
@property (nonatomic) NSTimeInterval sent, gone;
@end

@interface Log : NSObject
+ (void)seen:(NSArray<NSDictionary *> *)messages names:(NSDictionary<NSNumber *, NSString *> *)names acc:(NSString *)acc;
+ (void)gone:(NSArray<NSNumber *> *)ids channel:(int64_t)channel acc:(NSString *)acc;
+ (void)find:(NSString *)text done:(void (^)(NSArray<Row *> *))done;
+ (void)clear:(dispatch_block_t)done;
@end

void netStart(void);
void recStart(void);
void accStart(void);
void menuStart(void);
void veilChats(void);
