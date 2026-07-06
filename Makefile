APP_NAME := ClaudeManager
APP_BUNDLE := $(APP_NAME).app
INSTALL_DIR := /Applications

.PHONY: build install uninstall run clean

build:
	bash build.sh release

install: build
	rm -rf "$(INSTALL_DIR)/$(APP_BUNDLE)"
	cp -R "$(APP_BUNDLE)" "$(INSTALL_DIR)/"
	@echo "==> Installed to $(INSTALL_DIR)/$(APP_BUNDLE)"

uninstall:
	rm -rf "$(INSTALL_DIR)/$(APP_BUNDLE)"
	@echo "==> Removed $(INSTALL_DIR)/$(APP_BUNDLE)"

run: build
	open "$(APP_BUNDLE)"

clean:
	rm -rf .build "$(APP_BUNDLE)"
