#import "acc.h"
#import <dlfcn.h>
#import <objc/runtime.h>

#define SW __attribute__((swiftcall))
#define CX __attribute__((swift_context))
#define RS __attribute__((swift_indirect_result))

typedef struct { void *fun; void *ctx; } clo;
typedef SW void (*mkr)(RS void *, void *, CX void *);
typedef SW void (*blk)(RS void *, clo *, CX void *);
typedef SW void *(*trn)(bool, blk, void *, void *, CX void *);
typedef SW clo (*run)(clo, clo, clo, CX void *);

static void *sym(const char *nam) {
    return dlsym(RTLD_DEFAULT, nam);
}

id ivr(id obj, const char *nam) {
    if (!obj) return nil;
    Ivar var = class_getInstanceVariable(object_getClass(obj), nam);
    if (!var) return nil;
    void *ptr = *(void **)((char *)(__bridge void *)obj + ivar_getOffset(var));
    return (__bridge id)ptr;
}

static SW void new(RS void *out, clo *mod, CX void *ctx) {
    void *arr = sym("_swiftEmptyArrayStorage");
    char buf[256] = {0};
    if (arr) ((mkr)mod[5].fun)(buf, arr, mod[5].ctx);
}

BOOL add(id mgr) {
    trn act = (trn)sym("$s12TelegramCore14AccountManagerC11transaction14ignoreDisabled_14SwiftSignalKit0I0Cyqd__AF7NoErrorOGSb_qd__AA0cD8ModifierVyxGctlF");
    run beg = (run)sym("$s14SwiftSignalKit0B0C5start4next5error9completedAA10Disposable_pyxcSg_yq_cSgyycSgtF");
    void **typ = sym("$sytN");
    if (!mgr || !act || !beg || !typ) return NO;
    clo nul = {0};
    void *sig = act(false, new, NULL, typ + 1, (__bridge void *)mgr);
    beg(nul, nul, nul, sig);
    return YES;
}
