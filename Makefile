.PHONY: test demo verify

test:
	/usr/bin/python3 -m unittest discover -s tests -v

demo:
	xcrun swift examples/MakeWallpaper.swift
	./HelioSaver.command build/examples/Ridge.heic Ridge build/savers
	./HelioSaver.command "build/examples/Ridge Solar.heic" "Ridge Solar" build/savers

verify: test
	./tests/integration.sh
