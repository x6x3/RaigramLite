#import "lite.h"
#import <AVKit/AVKit.h>
#import <objc/runtime.h>

static void veil(UIView *view, BOOL on) {
    static UITextField *field;
    static UIView *canvas;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        field = [UITextField new];
        for (UIView *sub in field.subviews) if ([NSStringFromClass(sub.class) containsString:@"LayoutCanvasView"]) canvas = sub;
    });
    if (!canvas || !view) return;
    CALayer *old = canvas.layer;
    @try {
        [canvas setValue:view.layer forKey:@"layer"];
        field.secureTextEntry = on;
        field.secureTextEntry = !on;
        field.secureTextEntry = on;
        [canvas setValue:old forKey:@"layer"];
    } @catch (NSException *error) {}
}

@interface LiteWindow : UIWindow
@end
@implementation LiteWindow
@end

static LiteWindow *stage;
static IMP oldAppear, oldAdded;
static char buttonKey;

static UIColor *tint(void) { return UIColor.labelColor; }

@interface Deleted : UITableViewController <UISearchResultsUpdating>
@end

@implementation Deleted {
    NSArray<Row *> *_rows;
    UILabel *_empty;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Deleted Messages";
    UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
    search.searchResultsUpdater = self;
    search.obscuresBackgroundDuringPresentation = NO;
    self.navigationItem.searchController = search;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Clear" style:UIBarButtonItemStylePlain target:self action:@selector(clear)];
    _empty = [UILabel new];
    _empty.text = @"No deleted messages";
    _empty.textColor = UIColor.secondaryLabelColor;
    _empty.textAlignment = NSTextAlignmentCenter;
    _empty.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    [self load:@""];
}

- (void)load:(NSString *)text {
    __weak typeof(self) weak = self;
    [Log find:text done:^(NSArray<Row *> *rows) {
        typeof(self) me = weak;
        if (!me || ![text isEqualToString:me.navigationItem.searchController.searchBar.text ?: @""]) return;
        me->_rows = rows;
        me.tableView.backgroundView = rows.count ? nil : me->_empty;
        me.navigationItem.rightBarButtonItem.enabled = rows.count > 0;
        [me.tableView reloadData];
    }];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)search { [self load:search.searchBar.text ?: @""]; }

- (void)clear {
    UIAlertController *ask = [UIAlertController alertControllerWithTitle:@"Clear this list?" message:@"Messages kept in your chats stay there." preferredStyle:UIAlertControllerStyleAlert];
    [ask addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [ask addAction:[UIAlertAction actionWithTitle:@"Clear" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        [Log clear:^{ [self load:self.navigationItem.searchController.searchBar.text ?: @""]; }];
    }]];
    [self presentViewController:ask animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return _rows.count; }

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"row"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"row"];
    Row *row = _rows[path.row];
    NSString *date = [NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:row.sent] dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle];
    cell.textLabel.text = row.text.length ? row.text : @"Message";
    cell.textLabel.numberOfLines = 0;
    cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.detailTextLabel.text = [(row.place.length ? @[row.who, row.place, date] : @[row.who, date]) componentsJoinedByString:@", "];
    cell.detailTextLabel.numberOfLines = 0;
    cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)table contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)path point:(CGPoint)point {
    NSString *text = _rows[path.row].text;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray *more) {
        return [UIMenu menuWithTitle:@"" children:@[[UIAction actionWithTitle:@"Copy" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction *a) { UIPasteboard.generalPasteboard.string = text; }]]];
    }];
}

@end

@interface Calls : UITableViewController
@end

@implementation Calls {
    NSMutableArray<NSURL *> *_files;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Call Recordings";
    NSArray *all = [NSFileManager.defaultManager contentsOfDirectoryAtURL:dir(@"Calls") includingPropertiesForKeys:nil options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    _files = [[all sortedArrayUsingComparator:^NSComparisonResult(NSURL *a, NSURL *b) { return [b.lastPathComponent compare:a.lastPathComponent]; }] mutableCopy] ?: [NSMutableArray new];
    [self check];
}

- (void)check {
    UILabel *empty = [UILabel new];
    empty.text = @"No recordings";
    empty.textColor = UIColor.secondaryLabelColor;
    empty.textAlignment = NSTextAlignmentCenter;
    empty.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.tableView.backgroundView = _files.count ? nil : empty;
}

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return _files.count; }

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"row"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"row"];
    NSURL *url = _files[path.row];
    cell.textLabel.text = url.lastPathComponent.stringByDeletingPathExtension;
    cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    int time = (int)CMTimeGetSeconds([AVURLAsset assetWithURL:url].duration);
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%d:%02d", MAX(time, 0) / 60, MAX(time, 0) % 60];
    cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
    return cell;
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    AVPlayerViewController *player = [AVPlayerViewController new];
    player.player = [AVPlayer playerWithURL:_files[path.row]];
    [self presentViewController:player animated:YES completion:^{ [player.player play]; }];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)table trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)path {
    NSURL *url = _files[path.row];
    UIContextualAction *drop = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"Delete" handler:^(UIContextualAction *a, UIView *view, void (^done)(BOOL)) {
        BOOL gone = [NSFileManager.defaultManager removeItemAtURL:url error:nil];
        if (gone) {
            NSUInteger row = [self->_files indexOfObject:url];
            [self->_files removeObjectAtIndex:row];
            [table deleteRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:row inSection:0]] withRowAnimation:UITableViewRowAnimationAutomatic];
            [self check];
        }
        done(gone);
    }];
    UIContextualAction *share = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"Share" handler:^(UIContextualAction *a, UIView *view, void (^done)(BOOL)) {
        UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
        sheet.popoverPresentationController.sourceView = view;
        [self presentViewController:sheet animated:YES completion:nil];
        done(YES);
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[drop, share]];
}

@end

@interface Menu : UITableViewController
@end

@implementation Menu {
    NSArray<NSDictionary *> *_parts;
}

static NSDictionary *item(NSString *name, NSString *icon, int opt) { return @{ @"name": name, @"icon": icon, @"opt": @(opt) }; }
static NSDictionary *page(NSString *name, NSString *icon, Class cls) { return @{ @"name": name, @"icon": icon, @"page": cls }; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Raigram Lite";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(close)];
    _parts = @[
        @{ @"title": @"Ghost", @"rows": @[item(@"Ghost Mode", @"eye.slash", OptGhost), item(@"Hide Online", @"circle.dashed", OptOnline), item(@"Hide Typing", @"ellipsis.bubble", OptTyping),
            item(@"Hide Read Receipts", @"checkmark.message", OptSeen), item(@"Hide Listened and Viewed", @"waveform", OptHeard), item(@"Hide Story Views", @"circle.circle", OptStories)] },
        @{ @"title": @"Messages", @"rows": @[item(@"Keep Deleted Messages", @"trash.slash", OptDeleted), page(@"Deleted Messages", @"tray.full", Deleted.class), item(@"Keep Disappearing Messages", @"timer", OptVanish)] },
        @{ @"title": @"Calls", @"rows": @[item(@"Record Calls", @"record.circle", OptRecord), page(@"Call Recordings", @"play.circle", Calls.class)] },
        @{ @"title": @"Screenshots", @"rows": @[item(@"Hide Raigram Lite", @"wand.and.rays", OptVeilMenu), item(@"Hide Telegram", @"rectangle.dashed", OptVeilChats)] },
        @{ @"title": @"App", @"rows": @[item(@"Unlimited Accounts", @"person.2", OptAccounts), item(@"Button in Settings", @"button.programmable", OptButton)] },
    ];
}

- (void)close { [self.navigationController dismissViewControllerAnimated:YES completion:^{ stage.hidden = YES; stage = nil; }]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return _parts.count; }
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return [_parts[section][@"rows"] count]; }
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section { return _parts[section][@"title"]; }

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    NSDictionary *row = _parts[path.section][@"rows"][path.row];
    cell.textLabel.text = row[@"name"];
    cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.textLabel.numberOfLines = 0;
    cell.imageView.image = [UIImage systemImageNamed:row[@"icon"]] ?: [UIImage systemImageNamed:@"circle"];
    cell.imageView.tintColor = UIColor.secondaryLabelColor;
    if (row[@"page"]) {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    int opt = [row[@"opt"] intValue];
    UISwitch *toggle = [UISwitch new];
    toggle.on = opts[opt];
    toggle.tag = opt;
    toggle.accessibilityLabel = row[@"name"];
    BOOL part = opt >= OptOnline && opt <= OptStories;
    toggle.enabled = !part || opts[OptGhost];
    cell.textLabel.enabled = toggle.enabled;
    [toggle addTarget:self action:@selector(flip:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = toggle;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}

- (void)flip:(UISwitch *)toggle {
    optSet((Opt)toggle.tag, toggle.on);
    if (toggle.tag == OptVeilChats) veilChats();
    if (toggle.tag == OptVeilMenu) veil(stage, toggle.on);
    if (toggle.tag == OptGhost)
        for (UITableViewCell *cell in self.tableView.visibleCells) {
            UISwitch *other = (UISwitch *)cell.accessoryView;
            if (![other isKindOfClass:UISwitch.class] || other.tag < OptOnline || other.tag > OptStories) continue;
            other.enabled = cell.textLabel.enabled = toggle.on;
        }
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    Class cls = _parts[path.section][@"rows"][path.row][@"page"];
    if (cls) [self.navigationController pushViewController:[(UITableViewController *)[cls alloc] initWithStyle:UITableViewStylePlain] animated:YES];
}

@end

@interface Opener : NSObject <UIGestureRecognizerDelegate, UIAdaptivePresentationControllerDelegate>
@end

@implementation Opener

+ (instancetype)one {
    static Opener *one;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ one = [Opener new]; });
    return one;
}

- (void)open {
    if (stage) return;
    UIWindowScene *scene = nil;
    for (UIScene *any in UIApplication.sharedApplication.connectedScenes)
        if ([any isKindOfClass:UIWindowScene.class] && any.activationState == UISceneActivationStateForegroundActive) scene = (UIWindowScene *)any;
    stage = scene ? [[LiteWindow alloc] initWithWindowScene:scene] : [[LiteWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    stage.windowLevel = UIWindowLevelAlert - 1;
    stage.rootViewController = [UIViewController new];
    stage.hidden = NO;
    veil(stage, opts[OptVeilMenu]);
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:[[Menu alloc] initWithStyle:UITableViewStyleInsetGrouped]];
    nav.view.tintColor = tint();
    nav.presentationController.delegate = self;
    [stage.rootViewController presentViewController:nav animated:YES completion:nil];
}

- (void)presentationControllerDidDismiss:(UIPresentationController *)controller {
    stage.hidden = YES;
    stage = nil;
}

- (void)held:(UILongPressGestureRecognizer *)press { if (press.state == UIGestureRecognizerStateBegan) [self open]; }

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b { return YES; }

- (void)watch:(NSNotification *)note {
    UIWindow *window = note.object;
    if (![window isKindOfClass:UIWindow.class] || [window isKindOfClass:LiteWindow.class] || window.windowLevel != UIWindowLevelNormal) return;
    if (objc_getAssociatedObject(window, &buttonKey)) return;
    UILongPressGestureRecognizer *press = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
    press.numberOfTouchesRequired = 2;
    press.minimumPressDuration = 0.8;
    press.delegate = self;
    objc_setAssociatedObject(window, &buttonKey, press, OBJC_ASSOCIATION_RETAIN);
    [window addGestureRecognizer:press];
    if (opts[OptVeilChats]) veilChats();
}

@end

void veilChats(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows)
            if (![window isKindOfClass:LiteWindow.class]) for (UIView *view in window.subviews) veil(view, opts[OptVeilChats]);
    }
}

static void added(UIWindow *self, SEL cmd, UIView *view) {
    ((void (*)(id, SEL, id))oldAdded)(self, cmd, view);
    if (opts[OptVeilChats] && ![self isKindOfClass:LiteWindow.class]) veil(view, YES);
}

static BOOL settings(UIViewController *controller) {
    NSString *name = NSStringFromClass(controller.class);
    if ([name hasSuffix:@"SettingsScreen"] && [name containsString:@"ProfileScreen"]) return YES;
    if (![name hasSuffix:@"PeerInfoScreenImpl"]) return NO;
    Ivar var = class_getInstanceVariable(controller.class, "isSettings");
    return var && *((uint8_t *)(__bridge void *)controller + ivar_getOffset(var)) == 1;
}

static void appear(UIViewController *self, SEL cmd, BOOL animated) {
    ((void (*)(id, SEL, BOOL))oldAppear)(self, cmd, animated);
    if (!settings(self)) return;
    UIButton *button = objc_getAssociatedObject(self, &buttonKey);
    if (!button && opts[OptButton]) {
        UIImageSymbolConfiguration *size = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
        button = [UIButton buttonWithType:UIButtonTypeSystem];
        [button setImage:[UIImage systemImageNamed:@"slider.horizontal.3" withConfiguration:size] forState:UIControlStateNormal];
        button.tintColor = tint();
        button.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
        button.layer.cornerRadius = 24;
        button.layer.shadowOpacity = 0.12;
        button.layer.shadowRadius = 8;
        button.layer.shadowOffset = CGSizeMake(0, 2);
        button.accessibilityLabel = @"Raigram Lite";
        button.translatesAutoresizingMaskIntoConstraints = NO;
        [button addTarget:Opener.one action:@selector(open) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:button];
        [NSLayoutConstraint activateConstraints:@[
            [button.widthAnchor constraintEqualToConstant:48], [button.heightAnchor constraintEqualToConstant:48],
            [button.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
            [button.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-(self.view.window.safeAreaInsets.bottom + 72)],
        ]];
        objc_setAssociatedObject(self, &buttonKey, button, OBJC_ASSOCIATION_RETAIN);
    }
    button.hidden = !opts[OptButton];
    [self.view bringSubviewToFront:button];
    veil(button, opts[OptVeilMenu]);
}

void menuStart(void) {
    swap(UIViewController.class, @selector(viewDidAppear:), (IMP)appear, &oldAppear);
    swap(UIWindow.class, @selector(didAddSubview:), (IMP)added, &oldAdded);
    [NSNotificationCenter.defaultCenter addObserver:Opener.one selector:@selector(watch:) name:UIWindowDidBecomeVisibleNotification object:nil];
}
