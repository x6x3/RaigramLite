#import <UIKit/UIKit.h>
#import "../src/lite.h"
__attribute__((objc_runtime_name("_TtC13ProfileScreen14SettingsScreen"))) @interface Fake : UIViewController <UITableViewDataSource> @end
@implementation Fake
- (void)viewDidLoad { [super viewDidLoad]; UITableView *t = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped]; t.dataSource = self; t.autoresizingMask = 18; [self.view addSubview:t]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return 14; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p { UITableViewCell *c = [UITableViewCell new]; c.textLabel.text = [NSString stringWithFormat:@"Setting %ld", (long)p.row + 1]; return c; }
@end
static NSString *maskOf(UIView *v) { return [NSString stringWithFormat:@"%@=%@", v.accessibilityLabel ?: NSStringFromClass(v.class), [v.layer valueForKey:@"disableUpdateMask"]]; }
static void report(void) {
    NSMutableArray *o = [NSMutableArray new];
    for (UIWindowScene *s in UIApplication.sharedApplication.connectedScenes) for (UIWindow *w in s.windows) { [o addObject:maskOf(w)]; for (UIView *v in w.subviews) [o addObject:maskOf(v)];
        UIViewController *n = w.rootViewController; if ([n isKindOfClass:UINavigationController.class]) for (UIView *v in ((UINavigationController *)n).topViewController.view.subviews) if ([v isKindOfClass:UIButton.class]) [o addObject:maskOf(v)]; }
    [[o componentsJoinedByString:@" | "] writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/mask"] atomically:YES encoding:4 error:nil];
}
@interface App : UIResponder <UIApplicationDelegate> @property (strong) UIWindow *window; @end
@implementation App
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[Fake new]];
    [self.window makeKeyAndVisible];
    [Log seen:@[@{ @"id": @1, @"place": @42, @"from": @42, @"out": @NO, @"date": @1766570000, @"text": @"See you at the cafe at 8, bring the charger please", @"kind": @"" },
                @{ @"id": @2, @"place": @-7, @"from": @43, @"out": @NO, @"date": @1766571000, @"text": @"", @"kind": @"Voice message" },
                @{ @"id": @3, @"place": @42, @"from": @42, @"out": @NO, @"date": @1766572000, @"text": @"أشوفك بكرة", @"kind": @"Photo" }]
        names:@{ @42: @"Sara Test", @43: @"Omar Test", @-7: @"Trip Group" } acc:@"a"];
    [Log gone:@[@1, @2, @3] channel:0 acc:@"a"];
    [NSTimer scheduledTimerWithTimeInterval:1.5 repeats:YES block:^(NSTimer *t) { report(); }];
    return YES; }
@end
int main(int c, char **v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"App"); } }
