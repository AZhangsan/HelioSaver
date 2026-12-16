APP = build/HelioSaver.app
SOURCES = $(shell find src -type f \( -name '*.m' -o -name '*.h' -o -name '*.swift' -o -name '*.plist' -o -name '*.strings' \))
EXAMPLES = wallpapers/Sydney-Opera-House.heic wallpapers/Leifeng-Pagoda.heic wallpapers/Louvre-Pyramid.heic

.PHONY: app dmg test demo verify

app: $(APP)/Contents/MacOS/HelioSaver

$(APP)/Contents/MacOS/HelioSaver: $(SOURCES) $(EXAMPLES) scripts/build_app.py scripts/Icon.swift LICENSE Makefile
	/usr/bin/python3 scripts/build_app.py

dmg: app
	./scripts/package_dmg.sh

test: app
	/usr/bin/python3 -m unittest discover -s tests -v

demo: app
	xcrun swift examples/MakeWallpaper.swift
	./HelioSaver.command build/examples/Ridge.heic Ridge build/savers
	./HelioSaver.command "build/examples/Ridge Solar.heic" "Ridge Solar" build/savers

verify: test
	./tests/integration.sh
