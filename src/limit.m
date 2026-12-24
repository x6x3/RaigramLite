#import "lite.h"
#import "acc.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static IMP old;

static BOOL named(id obj, NSString *name) { return [NSStringFromClass([obj class]) containsString:name]; }

static BOOL fromSettings(UINavigationController *nav, id cur) {
    NSArray *all = nav.viewControllers;
    NSUInteger pos = [all indexOfObjectIdenticalTo:cur];
    id top = pos == NSNotFound ? all.lastObject : pos > 0 ? all[pos - 1] : nil;
    if (named(top, @"TabBarController")) top = ivr(top, "currentController");
    return named(top, @"PeerInfoScreen") || named(top, @"SettingsScreen");
}

static void show(UIViewController *self, SEL cmd, BOOL animated) {
    ((void (*)(id, SEL, BOOL))old)(self, cmd, animated);
    UINavigationController *nav = self.navigationController;
    if (!opts[OptAccounts] || self.view.hidden || !fromSettings(nav, self)) return;
    if (!add(ivr(ivr(ivr(self, "context"), "sharedContextImpl"), "accountManager"))) return;
    self.view.hidden = YES;
    dispatch_async(dispatch_get_main_queue(), ^{ [nav popViewControllerAnimated:NO]; });
}

void accStart(void) {
    Class cls = objc_getClass("_TtC9PremiumUI18PremiumLimitScreen");
    if (cls && !old) swap(cls, @selector(viewWillAppear:), (IMP)show, &old);
}
