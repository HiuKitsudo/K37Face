STANDALONE ?= 0
ifeq ($(STANDALONE),1)
override THEOS_PACKAGE_SCHEME =
else
export THEOS_PACKAGE_SCHEME ?= rootless
ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
THEOS_PACKAGE_ARCH = iphoneos-arm64e
endif
endif
TARGET := iphone:clang:16.5:15.0
# Facebook App Store runs the arm64 slice. Package architecture is set by the jailbreak.
ARCHS = arm64
INSTALL_TARGET_PROCESSES = Facebook
include $(THEOS)/makefiles/common.mk

TWEAK_NAME = K37Face
PLUS_DIRS = Plus/Core $(wildcard Plus/UI/* Plus/Features/*)
K37Face_FILES = Tweak.xm FK3VNPrefs.m FK3VNSettingsViewController.mm FK3VNL10n.m FK3VNUIUtils.m FK3VNAboutViewController.mm
K37Face_FILES += $(foreach d,$(PLUS_DIRS),$(wildcard $(d)/*.m $(d)/*.mm $(d)/*.xm $(d)/*.c))
K37Face_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -I. $(addprefix -I,$(PLUS_DIRS)) -include Plus/Core/FK3VNNamespace.h -include Plus/Core/FBPEarly.h -DFBP_VERSION='@"1.20.1"'
K37Face_FRAMEWORKS = UIKit Foundation CoreFoundation Photos QuartzCore CoreGraphics CoreText AVFoundation AVKit CoreMedia CoreVideo VideoToolbox WebKit PhotosUI ImageIO CoreImage UniformTypeIdentifiers UserNotifications Security PushKit
ifeq ($(STANDALONE),1)
K37Face_LOGOS_DEFAULT_GENERATOR = internal
K37Face_CFLAGS += -DFK3VN_STANDALONE=1
K37Face_INSTALL_PATH = @rpath
else
K37Face_FILES := $(filter-out Plus/Core/LEMHook.m,$(K37Face_FILES))
K37Face_LIBRARIES = substrate
ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
K37Face_CFLAGS += -DFK3VN_ROOTHIDE=1
K37Face_LIBRARIES += roothide
endif
K37Face_INSTALL_PATH = /Library/MobileSubstrate/DynamicLibraries
endif
include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 Facebook || true"
