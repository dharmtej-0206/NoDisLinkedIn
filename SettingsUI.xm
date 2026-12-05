#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreText/CoreText.h>
#import <objc/runtime.h>
#import "Prefs.h"

@interface NoDisLISettingsVC : UITableViewController
@end

@implementation NoDisLISettingsVC

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    NoDisLIRegisterDefaultPrefs();
    self.title = @"NoDisLinkedIn";
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                             target:self
                             action:@selector(closeTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:@"Apply"
                style:UIBarButtonItemStyleDone
               target:self
               action:@selector(applyTapped)];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)applyTapped {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Restart LinkedIn?"
                                                                   message:@"Restarting applies your accent color and theme everywhere."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Restart" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a) {
        [[NSUserDefaults standardUserDefaults] synchronize];
        exit(0);
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 1; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return @"Appearance"; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 2; }

- (NSString *)accentDisplayName {
    NSString *k = NoDisLIString(kNoDisLIAccentColor);
    if ([k isEqualToString:@"default"])    return @"Default LinkedIn Blue";
    if ([k isEqualToString:@"blue"])       return @"Blue";
    if ([k isEqualToString:@"purple"])     return @"Purple";
    if ([k isEqualToString:@"pink"])       return @"Pink";
    if ([k isEqualToString:@"orange"])     return @"Orange";
    if ([k isEqualToString:@"teal"])       return @"Teal";
    if ([k isEqualToString:@"gold"])       return @"Gold";
    if ([k isEqualToString:@"monochrome"]) return @"Monochrome";
    return @"Red";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    if (ip.row == 0) {
        cell.textLabel.text = @"Accent Color";
        cell.detailTextLabel.text = [self accentDisplayName];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        cell.textLabel.text = @"AMOLED Dark Mode";
        cell.detailTextLabel.text = @"Pure #000000 black surfaces in Dark Mode";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = NoDisLIBool(kNoDisLIAMOLEDMode);
        [sw addTarget:self action:@selector(amoledChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    }
    return cell;
}

- (void)amoledChanged:(UISwitch *)sw {
    [[NSUserDefaults standardUserDefaults] setBool:sw.on forKey:kNoDisLIAMOLEDMode];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tableView deselectRowAtIndexPath:ip animated:YES];
    if (ip.row == 0) {
        NSArray<NSArray<NSString *> *> *presets = @[
            @[ @"Red (Default)",         @"red" ],
            @[ @"Blue",                  @"blue" ],
            @[ @"Purple",                @"purple" ],
            @[ @"Pink",                  @"pink" ],
            @[ @"Orange",                @"orange" ],
            @[ @"Teal",                  @"teal" ],
            @[ @"Gold",                  @"gold" ],
            @[ @"Monochrome",            @"monochrome" ],
            @[ @"Default LinkedIn Blue", @"default" ],
        ];
        NSString *cur = NoDisLIString(kNoDisLIAccentColor);
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Accent Color"
                                                                       message:@"Tap Apply afterward to restart LinkedIn."
                                                                preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSArray<NSString *> *p in presets) {
            NSString *label = [cur isEqualToString:p[1]] ? [NSString stringWithFormat:@"✓ %@", p[0]] : p[0];
            [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a) {
                [[NSUserDefaults standardUserDefaults] setObject:p[1] forKey:kNoDisLIAccentColor];
                [[NSUserDefaults standardUserDefaults] synchronize];
                [self.tableView reloadData];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        if (sheet.popoverPresentationController) {
            sheet.popoverPresentationController.sourceView = self.view;
            sheet.popoverPresentationController.sourceRect = CGRectMake(self.view.bounds.size.width / 2, self.view.bounds.size.height / 2, 1, 1);
        }
        [self presentViewController:sheet animated:YES completion:nil];
    }
}

@end

static UIWindow *NoDisLIKeyWindow(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (@available(iOS 13.0, *)) {
        for (UIScene *s in app.connectedScenes) {
            if ([s isKindOfClass:[UIWindowScene class]]) {
                for (UIWindow *w in ((UIWindowScene *)s).windows) {
                    if (w.isKeyWindow && !w.hidden && w.rootViewController) return w;
                }
            }
        }
    }
    return app.windows.firstObject;
}

void NoDisLIOpenSettings(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *win = NoDisLIKeyWindow();
        UIViewController *top = win.rootViewController;
        while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) {
            top = top.presentedViewController;
        }
        if (!top) return;
        if ([top isKindOfClass:[UINavigationController class]] &&
            [((UINavigationController *)top).topViewController isKindOfClass:[NoDisLISettingsVC class]]) {
            return;
        }
        NoDisLISettingsVC *vc = [[NoDisLISettingsVC alloc] init];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
        nav.modalPresentationStyle = UIModalPresentationPageSheet;
        [top presentViewController:nav animated:YES completion:nil];
    });
}

@interface NoDisLIGestureTarget : NSObject
- (void)openSettingsGesture:(UILongPressGestureRecognizer *)g;
- (void)openSettingsButton:(id)sender;
@end

@implementation NoDisLIGestureTarget
- (void)openSettingsGesture:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    NoDisLIOpenSettings();
}
- (void)openSettingsButton:(id)sender {
    NoDisLIOpenSettings();
}
@end

static NoDisLIGestureTarget *gLIGesture = nil;
static const void *kNoDisLIGestureKey = &kNoDisLIGestureKey;

id NoDisLIGestureTargetShared(void) {
    if (!gLIGesture) gLIGesture = [[NoDisLIGestureTarget alloc] init];
    return gLIGesture;
}

static void NoDisLIAttachGesture(UIWindow *window) {
    if (!window) return;
    NSString *cls = NSStringFromClass([window class]);
    if ([cls containsString:@"Keyboard"] || [cls containsString:@"StatusBar"] || [cls containsString:@"TextEffects"]) return;
    if ([objc_getAssociatedObject(window, kNoDisLIGestureKey) boolValue]) return;
    objc_setAssociatedObject(window, kNoDisLIGestureKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:NoDisLIGestureTargetShared() action:@selector(openSettingsGesture:)];
    lp.numberOfTouchesRequired = 3;
    lp.minimumPressDuration = 0.4;
    lp.cancelsTouchesInView = NO;
    [window addGestureRecognizer:lp];
}

%hook UIWindow
- (void)makeKeyAndVisible { %orig; NoDisLIAttachGesture(self); }
- (void)becomeKeyWindow   { %orig; NoDisLIAttachGesture(self); }
%end

void NoDisLIInitSettingsUI(void) {
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(__unused NSNotification *note) {
        NoDisLIAttachGesture(NoDisLIKeyWindow());
    }];
}
