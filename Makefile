.PHONY: app clean run build

APP = ViableOverlay.app
BINARY = .build/release/ViableOverlay

app: build
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp $(BINARY) $(APP)/Contents/MacOS/
	cp Info.plist $(APP)/Contents/
	cp AppIcon.icns $(APP)/Contents/Resources/
	@echo "Built $(APP)"

build:
	swift build -c release

clean:
	rm -rf $(APP) .build

run:
	swift run
