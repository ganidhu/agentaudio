BUNDLE     := AgentAudio.driver
EXEC       := AgentAudio
SRC        := src/AgentAudio.swift
CLI_SRC    := cli/agentaudio.swift
HAL_DIR    := /Library/Audio/Plug-Ins/HAL
CODESIGN_IDENTITY ?= -
DEPLOY     := 11.0
ARCHS      := arm64 x86_64
SWIFTFLAGS := -O -parse-as-library -emit-library -Xlinker -bundle -framework CoreAudio -framework CoreFoundation
BUILD      := build

.PHONY: all driver cli install uninstall reload clean
all: driver cli

driver: $(BUNDLE)

$(BUNDLE): $(SRC) Info.plist
	rm -rf $(BUNDLE) $(BUILD)
	mkdir -p $(BUNDLE)/Contents/MacOS $(BUILD)
	for arch in $(ARCHS); do \
		swiftc $(SWIFTFLAGS) -target $$arch-apple-macos$(DEPLOY) -module-name $(EXEC) -o $(BUILD)/$(EXEC)-$$arch $(SRC); \
	done
	lipo -create $(addprefix $(BUILD)/$(EXEC)-,$(ARCHS)) -output $(BUNDLE)/Contents/MacOS/$(EXEC)
	cp Info.plist $(BUNDLE)/Contents/Info.plist
	codesign --force --sign "$(CODESIGN_IDENTITY)" $(BUNDLE)
	rm -rf $(BUILD)
	@echo "Built $(BUNDLE)"

cli: agentaudio

agentaudio: $(CLI_SRC)
	swiftc -O -o $@ $(CLI_SRC) -framework AVFoundation -framework CoreAudio

install: driver cli
	sudo rm -rf "$(HAL_DIR)/$(BUNDLE)"
	sudo cp -R $(BUNDLE) "$(HAL_DIR)/"
	sudo chown -R root:wheel "$(HAL_DIR)/$(BUNDLE)"
	sudo cp agentaudio /usr/local/bin/agentaudio
	sudo killall coreaudiod || true
	@echo 'Installed. Select "AgentAudio" as input or output.'

uninstall:
	sudo rm -rf "$(HAL_DIR)/$(BUNDLE)"
	sudo rm -f /usr/local/bin/agentaudio
	sudo killall coreaudiod || true

reload:
	sudo killall coreaudiod || true

clean:
	rm -rf $(BUNDLE) $(BUILD) agentaudio
