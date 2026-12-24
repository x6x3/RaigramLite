#import "lite.h"
#import <UIKit/UIKit.h>

__attribute__((constructor)) static void load(void) {
    if (![NSBundle.mainBundle.bundlePath hasSuffix:@".app"]) return;
    optLoad();
    netStart();
    recStart();
    accStart();
    menuStart();
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
        netStart();
        accStart();
    }];
}
