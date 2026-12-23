export IX := $(abspath ../../..)
port := $(patsubst $(IX)/src/%,%,$(CURDIR))
export DESTDIR := $(CURDIR)/src/out

.PHONY: get update build clean distclean
get update:
	@$(IX)/bin/get $(port) $@

build: get
	@test -d src/root && test -z "$$(find . -maxdepth 1 -type f -newer src/root -print -quit)" || (set -e; \
	    echo "build $(port)"; rm -rf src/out; mkdir src/out; \
	    if test -x src/build; then src/build; else ./build; fi; \
	    rm -rf src/root; mv src/out src/root)

clean:
	@for f in src/*; do case $$f in src/tree|src/url|src/build) ;; *) rm -rf "$$f";; esac; done

distclean:
	@rm -rf src
