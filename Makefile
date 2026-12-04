CLI_SRC := cli/agentaudio.swift
HAL_DIR := /Library/Audio/Plug-Ins/HAL
DEVICES ?= 1

.PHONY: all driver cli install uninstall reload clean
all: driver cli

driver:
	DEVICES=$(DEVICES) ./scripts/build.sh

cli: agentaudio

agentaudio: $(CLI_SRC)
	swiftc -O -o $@ $(CLI_SRC) -framework AVFoundation -framework CoreAudio

install: driver cli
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
	rm -rf dist build-driver agentaudio
