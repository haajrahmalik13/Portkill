PREFIX ?= /usr/local
BINDIR := $(DESTDIR)$(PREFIX)/bin
PYTHON ?= python3

.PHONY: install uninstall gui test lint check

install:
	install -d $(BINDIR)
	install -m 755 portkill $(BINDIR)/portkill
	@echo "installed: $(BINDIR)/portkill"

uninstall:
	rm -f $(BINDIR)/portkill

gui:
	$(PYTHON) gui/portkill_gui.py

test:
	bats test
	$(PYTHON) -m unittest discover -s test -p 'test_*.py'

lint:
	shellcheck portkill menubar/portkill.10s.sh
	$(PYTHON) -m py_compile gui/portkill_core.py gui/portkill_gui.py

check: lint test
