.PHONY: all build test test-h test-py install clean

HLC ?= hlc
HLLIBS_DIR ?= ../hllibs
PREFIX ?= $(HOME)/.local
DESTDIR ?=
PYTHON ?= python3

INC_FLAGS = -I src -I build/.inc -I $(HLLIBS_DIR)/hlgui/src -I $(HLLIBS_DIR)/hlgraphics/src -I $(HLLIBS_DIR)/hlwin/src

all: build

build/.inc:
	mkdir -p build/.inc
	@case "$(HLLIBS_DIR)" in \
		/*) base="$(HLLIBS_DIR)" ;; \
		*) base="../../$(HLLIBS_DIR)" ;; \
	esac; \
	ln -sfn "$$base/hlgui/src" build/.inc/hlgui; \
	ln -sfn "$$base/hlgraphics/src" build/.inc/hlgraphics; \
	ln -sfn "$$base/hlwin/src" build/.inc/hlwin

build: build/.inc
	$(HLC) -O2 $(INC_FLAGS) src/main.hln -o build/hlbench
	$(HLC) -O2 $(INC_FLAGS) src/gui_main.hln -o build/hlbench-gui

test-h: build/.inc
	$(HLC) test $(INC_FLAGS) tests/

test-py: build
	$(PYTHON) -m unittest discover -s tests -p "test_*.py" -v

test: test-h test-py

install: build
	install -d "$(DESTDIR)$(PREFIX)/bin" "$(DESTDIR)$(PREFIX)/share/hbench" \
		"$(DESTDIR)$(PREFIX)/share/applications" "$(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps"
	install -m 755 build/hlbench "$(DESTDIR)$(PREFIX)/bin/hlbench"
	install -m 755 build/hlbench-gui "$(DESTDIR)$(PREFIX)/bin/hlbench-gui"
	rm -rf "$(DESTDIR)$(PREFIX)/share/hbench/benchmarks"
	cp -R benchmarks "$(DESTDIR)$(PREFIX)/share/hbench/benchmarks"
	sed -e "s|^TryExec=.*|TryExec=$(PREFIX)/bin/hlbench-gui|" \
	    -e "s|^Exec=.*|Exec=$(PREFIX)/bin/hlbench-gui|" \
	    assets/hlbench-gui.desktop > "$(DESTDIR)$(PREFIX)/share/applications/hlbench-gui.desktop"
	install -m 644 assets/hbench.svg "$(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/hbench.svg"
	@if [ -z "$(DESTDIR)" ]; then \
		sh scripts/install.sh --local --offline --prefix "$(PREFIX)"; \
	fi

clean:
	rm -rf build/hlbench build/hlbench-gui build/.inc
