THEOS_DEVICE_IP = 127.0.0.1
ARCHS = arm64
TARGET = iphone:clang:16.2:15.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = NoDisLinkedIn
NoDisLinkedIn_FILES = Tweak.xm AppGroupFix.xm BlockFeedAndShorts.xm ThemeAndAccent.xm SettingsUI.xm
NoDisLinkedIn_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
NoDisLinkedIn_FRAMEWORKS = UIKit Foundation QuartzCore CoreGraphics CoreText Security
NoDisLinkedIn_LOGOS_DEFAULT_GENERATOR = internal

include $(THEOS_MAKE_PATH)/tweak.mk
