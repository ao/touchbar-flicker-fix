CFLAGS = -fobjc-arc -Wall -Wextra -Werror -O2
FRAMEWORKS = -framework Foundation -framework CoreGraphics -framework IOKit

all: build/keep-touchbar-awake tools

tools: build/tbctl build/tbstate

build/keep-touchbar-awake: src/main.m
	@mkdir -p build
	clang $(CFLAGS) $(FRAMEWORKS) -o $@ $<

build/tbctl: tools/tbctl.m
	@mkdir -p build
	clang $(CFLAGS) -framework Foundation -o $@ $<

build/tbstate: tools/tbstate.m
	@mkdir -p build
	clang $(CFLAGS) $(FRAMEWORKS) -o $@ $<

test: tools
	tests/check.sh

clean:
	rm -rf build

.PHONY: all tools test clean
