#import <Foundation/Foundation.h>
#import "Prefs.h"

extern void NoDisLIInitSettingsUI(void);

%ctor {
    @autoreleasepool {
        NoDisLIRegisterDefaultPrefs();
        NoDisLIInitSettingsUI();
    }
}
