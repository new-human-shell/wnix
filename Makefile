.DEFAULT_GOAL := iso

SOURCE_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
PREFIX ?= $(HOME)/.local
NIXPKGS_REPO ?= https://github.com/NixOS/nixpkgs.git
NIXPKGS_REV ?= $(shell cat "$(SOURCE_ROOT)/nixpkgs.rev")
NIXPKGS ?= $(abspath src/nixpkgs)

.PHONY: iso gui minimal both source clean install uninstall wnix.iso wnix-minimal.iso db db-run

db:
	@printf '%s\n' '{"version":1,"kind":"launch","target":"db-run","title":"Wnix","notes":"# Wnix\n\nLaunch opens the graphical installer in QEMU with a disposable virtual disk. Run `make` for `wnix.iso` or `make minimal` for the terminal image. See `README.md` for the installer workflow."}'

db-run:
	@"$(SOURCE_ROOT)/bin/wnix" open

define build_iso
nix-build "$(NIXPKGS)/nixos" -I "nixpkgs=$(NIXPKGS)" \
	-I "nixos-config=$(SOURCE_ROOT)/$(1)" -A config.system.build.isoImage -o "$(2)"
ln -sfnT "$(2)/iso/$@" "$@"
endef

iso gui: wnix.iso

minimal: wnix-minimal.iso

both: gui minimal

wnix.iso: source
	$(call build_iso,iso-gui.nix,result)

wnix-minimal.iso: source
	$(call build_iso,iso.nix,result-minimal)

source:
	@if test ! -f "$(NIXPKGS)/nixos/default.nix"; then \
		set -eu; \
		stage=$$(mktemp -d .src.XXXXXXXX); \
		trap 'rm -rf -- "$$stage"' EXIT; \
		git init --quiet "$$stage/nixpkgs"; \
		git -C "$$stage/nixpkgs" remote add origin "$(NIXPKGS_REPO)"; \
		git -C "$$stage/nixpkgs" fetch --depth 1 origin "$(NIXPKGS_REV)"; \
		git -C "$$stage/nixpkgs" checkout --quiet --detach FETCH_HEAD; \
		mkdir -p "$(dir $(NIXPKGS))"; \
		mv -T --no-clobber -- "$$stage/nixpkgs" "$(NIXPKGS)"; \
		test -f "$(NIXPKGS)/nixos/default.nix"; \
	fi

clean:
	@for path in wnix.iso wnix-minimal.iso result result-minimal; do \
		if test -L "$$path"; then unlink "$$path"; fi; \
	done

install:
	install -Dm755 "$(SOURCE_ROOT)/bin/wnix" "$(DESTDIR)$(PREFIX)/bin/wnix"
	install -d "$(DESTDIR)$(PREFIX)/lib/wnix"
	cd "$(SOURCE_ROOT)" && cp -R Makefile README.md bin default.nix installer iso-common.nix iso-gui.nix iso.nix nixpkgs.rev "$(DESTDIR)$(PREFIX)/lib/wnix/"

uninstall:
	rm -f "$(DESTDIR)$(PREFIX)/bin/wnix"
	rm -rf "$(DESTDIR)$(PREFIX)/lib/wnix"
