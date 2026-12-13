.PHONY: build

build:
	xcodebuild -project Touch-Tab.xcodeproj -scheme Touch-Tab \
		-configuration Debug -destination 'platform=macOS,arch=$(shell uname -m)' \
		-derivedDataPath .build build
