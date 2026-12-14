.PHONY: ship gen build profile test test-sim

# Build, sign, and upload a new build to TestFlight.
ship:
	./scripts/upload-testflight.sh

# Regenerate the Xcode project from project.yml.
gen:
	xcodegen generate

# Build for the simulator (sanity check).
build: gen
	xcodebuild -project Meowdoku.xcodeproj -scheme Meowdoku \
	  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
	  -configuration Debug build

# (Re)mint the App Store distribution profile.
profile:
	python3 scripts/mint-profile.py

# Engine unit tests (Swift Testing) on the Mac host, no simulator needed.
test:
	./scripts/test-engine.sh

# Same tests through the Xcode MeowdokuTests target. Needs an iOS simulator runtime;
# pass one you own, e.g. make test-sim DEST='platform=iOS Simulator,name=iPhone 17'
DEST ?= platform=iOS Simulator,name=iPhone 17
test-sim: gen
	xcodebuild test -project Meowdoku.xcodeproj -scheme Meowdoku \
	  -destination '$(DEST)' -only-testing:MeowdokuTests
