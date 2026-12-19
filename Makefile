PYTHON ?= python3

.PHONY: check zip clean

# Offline checks: TOC, Lua 5.1 compile, Core.lua against a fake client, zip layout.
check:
	$(PYTHON) tools/check.py

# dist/SimpleCDMKeybinds-v<version>.zip (unzip into the AddOns folder).
zip: check
	$(PYTHON) -c "import sys; sys.path.insert(0, 'tools'); import check; print('built', check.build_zip())"

clean:
	rm -rf dist tools/__pycache__
