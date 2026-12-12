.PHONY: all build test install clean

HLC ?= hlc
HLLIBS_DIR ?= ../hllibs
PREFIX ?= /usr/local
DESTDIR ?=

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

test: build/.inc
	$(HLC) test $(INC_FLAGS) tests/

install: build
	install -d "$(DESTDIR)$(PREFIX)/bin"
	install -m 755 build/hlbench "$(DESTDIR)$(PREFIX)/bin/hlbench"
	install -m 755 build/hlbench-gui "$(DESTDIR)$(PREFIX)/bin/hlbench-gui"

clean:
	rm -rf build/hlbench build/hlbench-gui build/.inc
