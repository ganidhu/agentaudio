CLI_SRC := cli/agentaudio.swift
HAL_DIR := /Library/Audio/Plug-Ins/HAL
DEVICES ?= 2

.PHONY: all driver cli install uninstall reload clean
all: driver cli gui

driver:
	DEVICES=$(DEVICES) ./scripts/build.sh

cli: agentaudio

gui: driver cli
	./scripts/build-gui.sh

agentaudio: $(CLI_SRC)
	rm -rf build-cli
	mkdir -p build-cli
	for arch in arm64 x86_64; do 		swiftc -O -target $$arch-apple-macos11.0 -o build-cli/agentaudio-$$arch $(CLI_SRC) -framework AVFoundation -framework CoreAudio; 	done
	lipo -create build-cli/agentaudio-arm64 build-cli/agentaudio-x86_64 -output $@
	rm -rf build-cli

install: driver cli gui
	for bundle in dist/*.driver; do \
		sudo rm -rf "$(HAL_DIR)/$$(basename "$$bundle")"; \
		sudo cp -R "$$bundle" "$(HAL_DIR)/"; \
		sudo chown -R root:wheel "$(HAL_DIR)/$$(basename "$$bundle")"; \
	done
	sudo mkdir -p /usr/local/bin
	sudo cp agentaudio /usr/local/bin/agentaudio
	sudo killall coreaudiod || true
	@echo 'Installed. Run `agentaudio list` to inspect devices.'

uninstall:
	for bundle in /Library/Audio/Plug-Ins/HAL/AgentAudio*.driver; do \
		[ -e "$$bundle" ] && sudo rm -rf "$$bundle" || true; \
	done
	sudo rm -f /usr/local/bin/agentaudio
	sudo killall coreaudiod || true

reload:
	sudo killall coreaudiod || true

clean:
	rm -rf dist build-driver build-cli agentaudio
