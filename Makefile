APP = .build/Mirrim.app
PLIST = $(APP)/Contents/Info.plist
SWIFT_PATHS = Package.swift Sources Tests Scripts
BUILD_FLAGS = -c release
SIGN_IDENTITY = -

.PHONY: run test lint format verify dmg

verify: Resources/Mirrim.icns
	swift build $(BUILD_FLAGS)
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp Resources/Info.plist "$(APP)/Contents/"
	cp Resources/Mirrim.icns LICENSE "$(APP)/Contents/Resources/"
	install -m 755 "$$(swift build $(BUILD_FLAGS) --show-bin-path)/Mirrim" "$(APP)/Contents/MacOS/Mirrim"
	xcrun strip -S "$(APP)/Contents/MacOS/Mirrim"
	codesign --force --sign "$(SIGN_IDENTITY)" "$(APP)"
	plutil -lint "$(PLIST)"
	cmp Resources/Info.plist "$(PLIST)"
	test "$$(plutil -extract CFBundleIdentifier raw -o - "$(PLIST)")" = one.eux.mirrim
	test "$$(plutil -extract LSUIElement raw -expect bool -o - "$(PLIST)")" = true
	plutil -extract NSCameraUsageDescription raw -expect string -o - "$(PLIST)" | grep -q '[^[:space:]]'
	test -x "$(APP)/Contents/MacOS/Mirrim"
	cmp Resources/Mirrim.icns "$(APP)/Contents/Resources/Mirrim.icns"
	cmp LICENSE "$(APP)/Contents/Resources/LICENSE"
	codesign --verify --strict --verbose=2 "$(APP)"

Resources/Mirrim.icns: Scripts/GenerateIcon.swift
	mkdir -p .build/Mirrim.iconset
	swift $<
	iconutil -c icns .build/Mirrim.iconset -o $@

run: verify
	open "$(APP)"

test:
	swift test

lint:
	bash -n build-dmg.sh
	xcrun swift-format lint --configuration .swift-format --recursive --strict $(SWIFT_PATHS)

format:
	xcrun swift-format format --configuration .swift-format --recursive --in-place $(SWIFT_PATHS)

dmg:
	./build-dmg.sh
