XCODEBUILD = xcodebuild -project Touch-Tab.xcodeproj -derivedDataPath .build
LOCAL = -configuration Debug -destination 'platform=macOS,arch=$(shell uname -m)'
RELEASE_APP = .build/Build/Products/Release/Touch-Tab.app

# To sign Debug builds with Apple Development, put DEVELOPMENT_TEAM = YOUR_TEAM_ID in Local.mk.
DEVELOPMENT_TEAM :=
-include Local.mk

ifneq ($(strip $(DEVELOPMENT_TEAM)),)
DEBUG_SIGNING = DEVELOPMENT_TEAM="$(DEVELOPMENT_TEAM)" CODE_SIGN_IDENTITY="Apple Development"
endif

.PHONY: build run test release

build:
	$(XCODEBUILD) -scheme Touch-Tab $(LOCAL) $(DEBUG_SIGNING) build

run: build
	open ".build/Build/Products/Debug/Touch-Tab Debug.app"

test:
	$(XCODEBUILD) -scheme Touch-TabTests $(LOCAL) test

release:
	$(XCODEBUILD) -scheme Touch-Tab -configuration Release -destination 'generic/platform=macOS' \
		CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO build
	lipo "$(RELEASE_APP)/Contents/MacOS/Touch-Tab" -verify_arch arm64
	lipo "$(RELEASE_APP)/Contents/MacOS/Touch-Tab" -verify_arch x86_64
	codesign --verify --strict "$(RELEASE_APP)"
	ditto -c -k --keepParent "$(RELEASE_APP)" .build/Touch-Tab.zip
