#import <UIKit/UIKit.h>
#import "Prefs.h"

static UIColor *NoDisLISelectedAccent(BOOL isDark, CGFloat alpha) {
    NSString *key = NoDisLIString(kNoDisLIAccentColor);
    if ([key isEqualToString:@"default"]) return nil;
    if ([key isEqualToString:@"blue"]) {
        return isDark ? [UIColor colorWithRed:0.18 green:0.55 blue:1.00 alpha:alpha]
                      : [UIColor colorWithRed:0.00 green:0.44 blue:0.95 alpha:alpha];
    }
    if ([key isEqualToString:@"purple"]) {
        return isDark ? [UIColor colorWithRed:0.68 green:0.38 blue:1.00 alpha:alpha]
                      : [UIColor colorWithRed:0.52 green:0.20 blue:0.90 alpha:alpha];
    }
    if ([key isEqualToString:@"pink"]) {
        return isDark ? [UIColor colorWithRed:1.00 green:0.25 blue:0.58 alpha:alpha]
                      : [UIColor colorWithRed:0.90 green:0.14 blue:0.46 alpha:alpha];
    }
    if ([key isEqualToString:@"orange"]) {
        return isDark ? [UIColor colorWithRed:1.00 green:0.58 blue:0.14 alpha:alpha]
                      : [UIColor colorWithRed:0.92 green:0.44 blue:0.04 alpha:alpha];
    }
    if ([key isEqualToString:@"teal"]) {
        return isDark ? [UIColor colorWithRed:0.14 green:0.82 blue:0.78 alpha:alpha]
                      : [UIColor colorWithRed:0.04 green:0.62 blue:0.60 alpha:alpha];
    }
    if ([key isEqualToString:@"gold"]) {
        return isDark ? [UIColor colorWithRed:1.00 green:0.80 blue:0.20 alpha:alpha]
                      : [UIColor colorWithRed:0.82 green:0.60 blue:0.04 alpha:alpha];
    }
    if ([key isEqualToString:@"monochrome"]) {
        return isDark ? [UIColor colorWithWhite:0.92 alpha:alpha]
                      : [UIColor colorWithWhite:0.12 alpha:alpha];
    }
    // Default: Red
    return isDark ? [UIColor colorWithRed:1.00 green:0.20 blue:0.27 alpha:alpha]
                  : [UIColor colorWithRed:0.86 green:0.12 blue:0.22 alpha:alpha];
}

static BOOL NoDisLIIsLinkedInBlueRGB(UIColor *resolved, CGFloat *outAlpha) {
    if (!resolved) return NO;
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![resolved getRed:&r green:&g blue:&b alpha:&a]) return NO;
    if (a < 0.05) return NO;
    CGFloat h = 0, s = 0, v = 0, ha = 0;
    if (![resolved getHue:&h saturation:&s brightness:&v alpha:&ha]) return NO;
    // Matches LinkedIn blues (#0A66C2, #0073B1, #70B5F9, #378FE9, #004182)
    if (h >= 0.53 && h <= 0.66 && s >= 0.32 && v >= 0.30 && b > r + 0.12) {
        if (outAlpha) *outAlpha = a;
        return YES;
    }
    return NO;
}

// Returns a dynamic UIColor if the input color is LinkedIn blue in Light or Dark traits.
static UIColor *NoDisLIRemapBlueIfNeeded(UIColor *color) {
    if (!color || ![NSThread isMainThread]) return nil;
    if ([NoDisLIString(kNoDisLIAccentColor) isEqualToString:@"default"]) return nil;

    @try {
        static UITraitCollection *lightTraits = nil;
        static UITraitCollection *darkTraits = nil;
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            lightTraits = [UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleLight];
            darkTraits  = [UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleDark];
        });

        UIColor *lightResolved = [color resolvedColorWithTraitCollection:lightTraits];
        UIColor *darkResolved  = [color resolvedColorWithTraitCollection:darkTraits];

        CGFloat la = 1.0, da = 1.0;
        BOOL lightBlue = NoDisLIIsLinkedInBlueRGB(lightResolved, &la);
        BOOL darkBlue  = NoDisLIIsLinkedInBlueRGB(darkResolved, &da);
        if (!lightBlue && !darkBlue) return nil;

        return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            BOOL isDark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
            UIColor *resolved = [color resolvedColorWithTraitCollection:tc];
            CGFloat alpha = 1.0;
            if (NoDisLIIsLinkedInBlueRGB(resolved, &alpha)) {
                return NoDisLISelectedAccent(isDark, alpha) ?: resolved;
            }
            return resolved;
        }];
    } @catch (__unused NSException *e) {}
    return nil;
}

static BOOL NoDisLIIsDarkGreyRGB(UIColor *resolved) {
    if (!resolved) return NO;
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if ([resolved getRed:&r green:&g blue:&b alpha:&a]) {
        if (a < 0.85) return NO;
        if (r < 0.01 && g < 0.01 && b < 0.01) return NO;
        CGFloat maxC = MAX(r, MAX(g, b));
        CGFloat minC = MIN(r, MIN(g, b));
        return (maxC <= 0.20 && (maxC - minC) <= 0.07);
    }
    CGFloat w = 0;
    if ([resolved getWhite:&w alpha:&a]) {
        return (a >= 0.85 && w > 0.01 && w <= 0.20);
    }
    return NO;
}

// Wraps dark-grey surfaces in a dynamic UIColor so Light Mode is NEVER turned black.
static UIColor *NoDisLIAMOLEDColorIfNeeded(UIColor *color) {
    if (!color || ![NSThread isMainThread]) return nil;
    if (!NoDisLIBool(kNoDisLIAMOLEDMode)) return nil;

    @try {
        static UITraitCollection *darkTraits = nil;
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            darkTraits = [UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleDark];
        });

        UIColor *darkResolved = [color resolvedColorWithTraitCollection:darkTraits];
        if (!NoDisLIIsDarkGreyRGB(darkResolved)) return nil;

        return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            UIColor *resolved = [color resolvedColorWithTraitCollection:tc];
            if (tc.userInterfaceStyle == UIUserInterfaceStyleDark && NoDisLIIsDarkGreyRGB(resolved)) {
                return [UIColor blackColor];
            }
            return resolved;
        }];
    } @catch (__unused NSException *e) {}
    return nil;
}

static BOOL NoDisLIShouldSkipAMOLED(UIView *view) {
    if (!view) return YES;
    if ([view isKindOfClass:[UITabBar class]] ||
        [view isKindOfClass:[UIVisualEffectView class]] ||
        [view isKindOfClass:[UIButton class]] ||
        [view isKindOfClass:[UISwitch class]] ||
        [view isKindOfClass:[UIImageView class]] ||
        [view isKindOfClass:[UILabel class]]) {
        return YES;
    }
    NSString *cls = NSStringFromClass([view class]);
    if (cls && ([cls containsString:@"TabBar"] ||
                [cls containsString:@"VisualEffect"] ||
                [cls containsString:@"Glass"] ||
                [cls containsString:@"Rive"] ||
                [cls containsString:@"Hosting"])) {
        return YES;
    }
    return NO;
}

%hook UIView

- (void)setBackgroundColor:(UIColor *)backgroundColor {
    if (![NSThread isMainThread] || !backgroundColor) {
        %orig;
        return;
    }
    UIColor *accent = NoDisLIRemapBlueIfNeeded(backgroundColor);
    if (accent) { %orig(accent); return; }

    if (!NoDisLIShouldSkipAMOLED(self)) {
        UIColor *amoled = NoDisLIAMOLEDColorIfNeeded(backgroundColor);
        if (amoled) { %orig(amoled); return; }
    }
    %orig;
}

- (void)setTintColor:(UIColor *)tintColor {
    if (![NSThread isMainThread] || !tintColor) {
        %orig;
        return;
    }
    UIColor *accent = NoDisLIRemapBlueIfNeeded(tintColor);
    %orig(accent ?: tintColor);
}

%end

%hook UILabel

- (void)setTextColor:(UIColor *)textColor {
    if (![NSThread isMainThread] || !textColor) { %orig; return; }
    UIColor *accent = NoDisLIRemapBlueIfNeeded(textColor);
    %orig(accent ?: textColor);
}

- (void)setAttributedText:(NSAttributedString *)attributedText {
    if (![NSThread isMainThread] || !attributedText || attributedText.length == 0 ||
        [NoDisLIString(kNoDisLIAccentColor) isEqualToString:@"default"]) {
        %orig;
        return;
    }
    @try {
        __block NSMutableAttributedString *mut = nil;
        [attributedText enumerateAttribute:NSForegroundColorAttributeName
                                   inRange:NSMakeRange(0, attributedText.length)
                                   options:0
                                usingBlock:^(id value, NSRange range, __unused BOOL *stop) {
            if ([value isKindOfClass:[UIColor class]]) {
                UIColor *accent = NoDisLIRemapBlueIfNeeded((UIColor *)value);
                if (accent) {
                    if (!mut) mut = [attributedText mutableCopy];
                    [mut addAttribute:NSForegroundColorAttributeName value:accent range:range];
                }
            }
        }];
        if (mut) {
            %orig(mut);
            return;
        }
    } @catch (__unused NSException *e) {}
    %orig;
}

%end

%hook UIButton
- (void)setTitleColor:(UIColor *)color forState:(UIControlState)state {
    if (![NSThread isMainThread] || !color) { %orig; return; }
    UIColor *accent = NoDisLIRemapBlueIfNeeded(color);
    %orig(accent ?: color, state);
}
%end

%hook UISwitch
- (void)setOnTintColor:(UIColor *)onTintColor {
    if (![NSThread isMainThread] || !onTintColor) { %orig; return; }
    UIColor *accent = NoDisLIRemapBlueIfNeeded(onTintColor);
    %orig(accent ?: onTintColor);
}
%end
