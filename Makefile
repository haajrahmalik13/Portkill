PREFIX ?= /usr/local
BINDIR := $(DESTDIR)$(PREFIX)/bin

.PHONY: install uninstall test lint check

install:
	install -d $(BINDIR)
	install -m 755 portkill $(BINDIR)/portkill
	@echo "installed: $(BINDIR)/portkill"

uninstall:
	rm -f $(BINDIR)/portkill

test:
	bats test

lint:
	shellcheck portkill menubar/portkill.10s.sh

check: lint test
