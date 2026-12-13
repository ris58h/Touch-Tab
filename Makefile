XCODEBUILD = xcodebuild -project Touch-Tab.xcodeproj -derivedDataPath .build
LOCAL = -configuration Debug -destination 'platform=macOS,arch=$(shell uname -m)'

.PHONY: build test

build:
	$(XCODEBUILD) -scheme Touch-Tab $(LOCAL) build

test:
	$(XCODEBUILD) -scheme Touch-TabTests $(LOCAL) test
