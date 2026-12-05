#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "Prefs.h"

extern void NoDisLIOpenSettings(void);
extern id NoDisLIGestureTargetShared(void);

static const NSInteger kNoDisLIHomeOverlayTag = 884421;
static __weak UIViewController *gHomeTabRootVC = nil;
static __weak UINavigationController *gHomeTabNavVC = nil;

static UIColor *NoDisLIButtonAccentColor(void) {
    NSString *key = NoDisLIString(kNoDisLIAccentColor);
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL isDark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        if ([key isEqualToString:@"default"]) {
            return isDark ? [UIColor colorWithRed:0.44 green:0.71 blue:0.98 alpha:1.0]
                          : [UIColor colorWithRed:0.04 green:0.40 blue:0.76 alpha:1.0];
        }
        if ([key isEqualToString:@"blue"]) {
            return isDark ? [UIColor colorWithRed:0.18 green:0.55 blue:1.00 alpha:1.0]
                          : [UIColor colorWithRed:0.00 green:0.44 blue:0.95 alpha:1.0];
        }
        if ([key isEqualToString:@"purple"]) {
            return isDark ? [UIColor colorWithRed:0.68 green:0.38 blue:1.00 alpha:1.0]
                          : [UIColor colorWithRed:0.52 green:0.20 blue:0.90 alpha:1.0];
        }
        if ([key isEqualToString:@"pink"]) {
            return isDark ? [UIColor colorWithRed:1.00 green:0.25 blue:0.58 alpha:1.0]
                          : [UIColor colorWithRed:0.90 green:0.14 blue:0.46 alpha:1.0];
        }
        if ([key isEqualToString:@"orange"]) {
            return isDark ? [UIColor colorWithRed:1.00 green:0.58 blue:0.14 alpha:1.0]
                          : [UIColor colorWithRed:0.92 green:0.44 blue:0.04 alpha:1.0];
        }
        if ([key isEqualToString:@"teal"]) {
            return isDark ? [UIColor colorWithRed:0.14 green:0.82 blue:0.78 alpha:1.0]
                          : [UIColor colorWithRed:0.04 green:0.62 blue:0.60 alpha:1.0];
        }
        if ([key isEqualToString:@"gold"]) {
            return isDark ? [UIColor colorWithRed:1.00 green:0.80 blue:0.20 alpha:1.0]
                          : [UIColor colorWithRed:0.82 green:0.60 blue:0.04 alpha:1.0];
        }
        if ([key isEqualToString:@"monochrome"]) {
            return isDark ? [UIColor colorWithWhite:0.92 alpha:1.0]
                          : [UIColor colorWithWhite:0.12 alpha:1.0];
        }
        return isDark ? [UIColor colorWithRed:1.00 green:0.20 blue:0.27 alpha:1.0]
                      : [UIColor colorWithRed:0.86 green:0.12 blue:0.22 alpha:1.0];
    }];
}

static BOOL NoDisLIIsShortsTitle(NSString *s) {
    if (!s || s.length == 0) return NO;
    NSString *lower = s.lowercaseString;
    return ([lower isEqualToString:@"video"] ||
            [lower isEqualToString:@"videos"] ||
            [lower isEqualToString:@"shorts"] ||
            [lower containsString:@"video feed"] ||
            [lower containsString:@"shortform"]);
}

static BOOL NoDisLIIsShortsTabVC(UIViewController *vc) {
    if (!vc) return NO;
    @try {
        if (NoDisLIIsShortsTitle(vc.tabBarItem.title) ||
            NoDisLIIsShortsTitle(vc.tabBarItem.accessibilityLabel)) {
            return YES;
        }
        NSString *acc = vc.tabBarItem.accessibilityIdentifier.lowercaseString ?: @"";
        if ([acc containsString:@"video"] || [acc containsString:@"short"]) return YES;

        UIViewController *root = vc;
        if ([vc isKindOfClass:[UINavigationController class]]) {
            root = ((UINavigationController *)vc).viewControllers.firstObject ?: vc;
        }
        NSString *cls = NSStringFromClass([root class]).lowercaseString ?: @"";
        return ([cls containsString:@"videofeed"] ||
                [cls containsString:@"shortform"] ||
                [cls containsString:@"shorts"]);
    } @catch (__unused NSException *e) {}
    return NO;
}

static BOOL NoDisLIViewHasShortsLabel(UIView *v, int depth) {
    if (!v || depth > 3) return NO;
    if (NoDisLIIsShortsTitle(v.accessibilityLabel)) return YES;
    NSString *aid = v.accessibilityIdentifier.lowercaseString ?: @"";
    if ([aid containsString:@"video_tab"] || [aid containsString:@"videotab"] || [aid containsString:@"shorts"]) {
        return YES;
    }
    if ([v isKindOfClass:[UILabel class]]) {
        if (NoDisLIIsShortsTitle(((UILabel *)v).text)) return YES;
    }
    for (UIView *sub in v.subviews) {
        if (NoDisLIViewHasShortsLabel(sub, depth + 1)) return YES;
    }
    return NO;
}

static UIView *NoDisLICreateFocusOverlay(void) {
    UIView *overlay = [[UIView alloc] init];
    overlay.tag = kNoDisLIHomeOverlayTag;
    overlay.backgroundColor = [UIColor systemBackgroundColor];
    overlay.userInteractionEnabled = YES; // Absorb all touches so hidden feed cannot scroll

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    titleLbl.text = @"Focus Mode";
    titleLbl.font = [UIFont systemFontOfSize:24 weight:UIFontWeightSemibold];
    titleLbl.textColor = [UIColor labelColor];
    titleLbl.textAlignment = NSTextAlignmentCenter;

    UILabel *subLbl = [[UILabel alloc] init];
    subLbl.translatesAutoresizingMaskIntoConstraints = NO;
    subLbl.text = @"Feed & Shorts hidden\nUse Search, Network, Jobs, or Messages";
    subLbl.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
    subLbl.textColor = [UIColor secondaryLabelColor];
    subLbl.textAlignment = NSTextAlignmentCenter;
    subLbl.numberOfLines = 0;

    UIButton *settingsBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    settingsBtn.translatesAutoresizingMaskIntoConstraints = NO;
    if (@available(iOS 15.0, *)) {
        UIButtonConfiguration *cfg = [UIButtonConfiguration tintedButtonConfiguration];
        cfg.title = @"NoDisLinkedIn Settings";
        cfg.image = [UIImage systemImageNamed:@"slider.horizontal.3"];
        cfg.imagePadding = 8.0;
        cfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        cfg.baseForegroundColor = NoDisLIButtonAccentColor();
        cfg.baseBackgroundColor = NoDisLIButtonAccentColor();
        settingsBtn.configuration = cfg;
    } else {
        [settingsBtn setTitle:@"NoDisLinkedIn Settings" forState:UIControlStateNormal];
        [settingsBtn setTitleColor:NoDisLIButtonAccentColor() forState:UIControlStateNormal];
    }
    [settingsBtn addTarget:NoDisLIGestureTargetShared()
                    action:@selector(openSettingsButton:)
          forControlEvents:UIControlEventTouchUpInside];

    [overlay addSubview:titleLbl];
    [overlay addSubview:subLbl];
    [overlay addSubview:settingsBtn];

    [NSLayoutConstraint activateConstraints:@[
        [titleLbl.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [titleLbl.centerYAnchor constraintEqualToAnchor:overlay.centerYAnchor constant:-36],

        [subLbl.topAnchor constraintEqualToAnchor:titleLbl.bottomAnchor constant:8],
        [subLbl.leadingAnchor constraintEqualToAnchor:overlay.leadingAnchor constant:36],
        [subLbl.trailingAnchor constraintEqualToAnchor:overlay.trailingAnchor constant:-36],

        [settingsBtn.topAnchor constraintEqualToAnchor:subLbl.bottomAnchor constant:24],
        [settingsBtn.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
    ]];

    return overlay;
}

static void NoDisLIBlockFeedScrollView(UIScrollView *sv) {
    if (!sv || ![NSThread isMainThread]) return;
    UIViewController *homeRoot = gHomeTabRootVC;
    if (!homeRoot || !homeRoot.isViewLoaded || !homeRoot.view) return;
    if (!sv.window || !sv.superview) return;
    if (CGRectGetHeight(sv.bounds) < 180.0 || CGRectGetWidth(sv.bounds) < 200.0) return;
    if (![sv isDescendantOfView:homeRoot.view]) return;

    // If Home tab is inside a UINavigationController, only block when on the root Home screen
    UINavigationController *nav = gHomeTabNavVC;
    if (nav && nav.viewControllers.count > 1) return;

    sv.hidden = YES;
    sv.alpha = 0.0;
    sv.scrollEnabled = NO;
    sv.userInteractionEnabled = NO;

    UIView *container = sv.superview;
    UIView *overlay = [container viewWithTag:kNoDisLIHomeOverlayTag];
    if (!overlay) {
        overlay = NoDisLICreateFocusOverlay();
        overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [container addSubview:overlay];
    }
    overlay.frame = sv.frame;
    [container bringSubviewToFront:overlay];
}

static void NoDisLIScanAndBlockInView(UIView *root, int depth) {
    if (!root || depth > 10 || root.tag == kNoDisLIHomeOverlayTag) return;
    if ([root isKindOfClass:[UICollectionView class]] || [root isKindOfClass:[UITableView class]]) {
        NoDisLIBlockFeedScrollView((UIScrollView *)root);
        return;
    }
    for (UIView *sub in root.subviews) {
        NoDisLIScanAndBlockInView(sub, depth + 1);
    }
}

static void NoDisLICaptureHomeTabFromTabBarController(UITabBarController *tbc) {
    if (!tbc || ![NSThread isMainThread]) return;
    NSArray<UIViewController *> *vcs = tbc.viewControllers;
    if (vcs.count == 0) return;

    UIViewController *homeTab = nil;
    for (UIViewController *vc in vcs) {
        NSString *t = vc.tabBarItem.title.lowercaseString ?: @"";
        NSString *a = vc.tabBarItem.accessibilityLabel.lowercaseString ?: @"";
        if ([t isEqualToString:@"home"] || [a isEqualToString:@"home"]) {
            homeTab = vc;
            break;
        }
    }
    if (!homeTab) homeTab = vcs.firstObject;
    if (!homeTab) return;

    UINavigationController *nav = nil;
    UIViewController *root = homeTab;

    if ([homeTab isKindOfClass:[UINavigationController class]]) {
        nav = (UINavigationController *)homeTab;
        root = nav.viewControllers.firstObject ?: homeTab;
    } else {
        for (UIViewController *child in homeTab.childViewControllers) {
            if ([child isKindOfClass:[UINavigationController class]]) {
                nav = (UINavigationController *)child;
                root = nav.viewControllers.firstObject ?: child;
                break;
            }
        }
    }

    gHomeTabNavVC = nav;
    gHomeTabRootVC = root;

    if (root.isViewLoaded && root.view) {
        NoDisLIScanAndBlockInView(root.view, 0);
    }
}

%hook UITabBar

- (void)layoutSubviews {
    %orig;
    if (![NSThread isMainThread]) return;
    @try {
        NSMutableArray<UIView *> *visibleButtons = [NSMutableArray array];
        BOOL hidAny = NO;

        for (UIView *sub in self.subviews) {
            NSString *cls = NSStringFromClass([sub class]) ?: @"";
            if ([cls containsString:@"TabBarButton"]) {
                if (NoDisLIViewHasShortsLabel(sub, 0)) {
                    sub.hidden = YES;
                    sub.alpha = 0.0;
                    sub.userInteractionEnabled = NO;
                    hidAny = YES;
                } else if (!sub.hidden && sub.alpha > 0.01) {
                    [visibleButtons addObject:sub];
                }
            }
        }

        // Re-space remaining tab buttons evenly across the bar when Shorts/Video tab is hidden
        if (hidAny && visibleButtons.count >= 2 && self.bounds.size.width > 100.0) {
            [visibleButtons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
                return a.frame.origin.x < b.frame.origin.x ? NSOrderedAscending : NSOrderedDescending;
            }];
            CGFloat totalW = self.bounds.size.width;
            CGFloat slotW = totalW / (CGFloat)visibleButtons.count;
            for (NSUInteger i = 0; i < visibleButtons.count; i++) {
                UIView *btn = visibleButtons[i];
                CGRect f = btn.frame;
                f.origin.x = round(i * slotW);
                f.size.width = round(slotW);
                btn.frame = f;
            }
        }
    } @catch (__unused NSException *e) {}
}

%end

%hook UITabBarController

- (void)setViewControllers:(NSArray<__kindof UIViewController *> *)viewControllers animated:(BOOL)animated {
    %orig;
    NoDisLICaptureHomeTabFromTabBarController(self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    NoDisLICaptureHomeTabFromTabBarController(self);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        NoDisLICaptureHomeTabFromTabBarController(self);
    });
}

- (void)viewDidLayoutSubviews {
    %orig;
    NoDisLICaptureHomeTabFromTabBarController(self);
}

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
    if ([NSThread isMainThread] && selectedIndex < self.viewControllers.count) {
        UIViewController *target = self.viewControllers[selectedIndex];
        if (NoDisLIIsShortsTabVC(target)) return;
    }
    %orig;
    NoDisLICaptureHomeTabFromTabBarController(self);
}

- (void)setSelectedViewController:(__kindof UIViewController *)selectedViewController {
    if ([NSThread isMainThread] && NoDisLIIsShortsTabVC(selectedViewController)) return;
    %orig;
    NoDisLICaptureHomeTabFromTabBarController(self);
}

%end

%hook UICollectionView

- (void)layoutSubviews {
    %orig;
    if (gHomeTabRootVC) {
        NoDisLIBlockFeedScrollView(self);
    }
}

%end

%hook UITableView

- (void)layoutSubviews {
    %orig;
    if (gHomeTabRootVC) {
        NoDisLIBlockFeedScrollView(self);
    }
}

%end
