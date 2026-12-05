#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

static NSString *const kNoDisLIAccentColor = @"NoDisLI_AccentColor"; // default @"red"
static NSString *const kNoDisLIAMOLEDMode  = @"NoDisLI_AMOLEDMode";  // default NO (optional)

static inline void NoDisLIRegisterDefaultPrefs(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{
            kNoDisLIAccentColor: @"red",
            kNoDisLIAMOLEDMode:  @NO,
        }];
    });
}

static inline BOOL NoDisLIBool(NSString *key) {
    NoDisLIRegisterDefaultPrefs();
    return [[NSUserDefaults standardUserDefaults] boolForKey:key];
}

static inline NSString *NoDisLIString(NSString *key) {
    NoDisLIRegisterDefaultPrefs();
    return [[NSUserDefaults standardUserDefaults] stringForKey:key] ?: @"red";
}
