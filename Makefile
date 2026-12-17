.PHONY: app dmg test demo verify

app:
	./scripts/xcode.sh -scheme HelioSaver -configuration Release build

dmg:
	./scripts/xcode.sh -scheme "HelioSaver DMG" -configuration Release build
	@echo "Output directory  $(CURDIR)/dist"

test: app
	./scripts/xcode.sh -scheme HelioSaver test
	/usr/bin/python3 -m unittest discover -s tests -v

demo: app
	xcrun swift examples/MakeWallpaper.swift
	./HelioSaver.command build/examples/Ridge.heic Ridge build/savers
	./HelioSaver.command "build/examples/Ridge Solar.heic" "Ridge Solar" build/savers

verify: test
	./tests/integration.sh
