PREFIX ?= /usr/local
BINDIR := $(DESTDIR)$(PREFIX)/bin
GUIDIR := $(DESTDIR)$(PREFIX)/share/portkill/gui
PYTHON ?= python3

.PHONY: install uninstall gui test lint check

install:
	install -d $(BINDIR) $(GUIDIR)
	install -m 755 portkill portkill-gui $(BINDIR)/
	install -m 644 gui/portkill_core.py gui/portkill_gui.py $(GUIDIR)/
	@echo "installed: $(BINDIR)/portkill and $(BINDIR)/portkill-gui"

uninstall:
	rm -f $(BINDIR)/portkill $(BINDIR)/portkill-gui
	rm -rf $(DESTDIR)$(PREFIX)/share/portkill

gui:
	./portkill-gui

test:
	bats test
	$(PYTHON) -m unittest discover -s test -p 'test_*.py'

lint:
	shellcheck portkill portkill-gui menubar/portkill.10s.sh
	$(PYTHON) -m py_compile gui/portkill_core.py gui/portkill_gui.py

check: lint test
