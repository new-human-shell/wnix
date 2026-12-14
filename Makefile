.DEFAULT_GOAL := gui

SOURCE_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
PREFIX ?= $(HOME)/.local
WNIX_YHWH_SOURCES ?=
export WNIX_YHWH_SOURCES

NIXPKGS_REPO ?= https://github.com/NixOS/nixpkgs.git
NIXPKGS_BRANCH ?= nixos-unstable
NIXPKGS ?= $(abspath $(if $(wildcard src/nixos/default.nix),src,src/nixpkgs))
ROOT_ENTERPRISE_REPO ?= https://github.com/thedynamiclinker/the-root-enterprise.git
ROOT_CHECKOUTS := $(abspath $(SOURCE_ROOT)/../../..) $(abspath $(SOURCE_ROOT)/../../../src/thedynamiclinker/the-root-enterprise)
ROOT_ENTERPRISE ?= $(or $(firstword $(foreach root,$(ROOT_CHECKOUTS),$(if $(wildcard $(root)/var/yamr),$(root)))),$(CURDIR)/src/root-enterprise)

.PHONY: iso gui minimal both source root-source pull clean install uninstall

.PHONY: db db-run
db:
	@printf '%s\n' '{"version":1,"kind":"launch","target":"db-run","title":"Wnix","notes":"# Wnix\n\nLaunch opens the graphical installer in QEMU with a disposable virtual disk. Run `make gui` to build the graphical USB image or `make minimal` for the terminal edition. See `README.md` for the media and installer workflow."}'

db-run:
	@bin/wnix open $(if $(wildcard result/iso/wnix-graphical-x86_64-linux.iso),,$(if $(wildcard ix-x86_64-linux.iso),--iso ix-x86_64-linux.iso))

define build_iso
WNIX_ROOT_ENTERPRISE="$(abspath $(ROOT_ENTERPRISE))" nix-build "$(NIXPKGS)/nixos" -I "nixpkgs=$(NIXPKGS)" \
	-I "nixos-config=$(SOURCE_ROOT)/$(1)" -A config.system.build.isoImage -o "$(2)"
@find -L "$(2)/iso" -maxdepth 1 -name '*.iso' -print
endef

iso: gui

gui: source root-source
	$(call build_iso,iso-gui.nix,result)

minimal: source root-source
	$(call build_iso,iso.nix,result-minimal)

both: gui minimal

source:
	@if test ! -f "$(NIXPKGS)/nixos/default.nix"; then \
		set -eu; \
		stage=$$(mktemp -d .src.XXXXXXXX); \
		trap 'rm -rf -- "$$stage"' EXIT; \
		git clone --depth 1 --branch "$(NIXPKGS_BRANCH)" "$(NIXPKGS_REPO)" "$$stage/nixpkgs"; \
		mkdir -p "$(dir $(NIXPKGS))"; \
		mv -T --no-clobber -- "$$stage/nixpkgs" "$(NIXPKGS)"; \
		test -f "$(NIXPKGS)/nixos/default.nix"; \
	fi

root-source:
	@if test "$(ROOT_ENTERPRISE)" = "$(CURDIR)/src/root-enterprise" && test ! -e "$(ROOT_ENTERPRISE)"; then \
		set -eu; \
		stage=$$(mktemp -d .src.XXXXXXXX); \
		trap 'rm -rf -- "$$stage"' EXIT; \
		git clone --depth 1 --branch master "$(ROOT_ENTERPRISE_REPO)" "$$stage/root-enterprise"; \
		mkdir -p src; \
		mv -T --no-clobber -- "$$stage/root-enterprise" "$(ROOT_ENTERPRISE)"; \
	fi
	@test -f "$(ROOT_ENTERPRISE)/etc/bashrc" && test -d "$(ROOT_ENTERPRISE)/etc/man" && test -d "$(ROOT_ENTERPRISE)/var/yamr" \
		|| { printf 'Root Enterprise payload checkout is incomplete at %s\n' "$(ROOT_ENTERPRISE)" >&2; exit 1; }

pull: source root-source
	"$(SOURCE_ROOT)/bin/gits" -C src -- pull --ff-only

clean:
	@if test -L result; then unlink result; fi
	@if test -L result-minimal; then unlink result-minimal; fi

install:
	install -Dm755 "$(SOURCE_ROOT)/bin/wnix" "$(DESTDIR)$(PREFIX)/bin/wnix"
	install -d "$(DESTDIR)$(PREFIX)/lib/wnix"
	cd "$(SOURCE_ROOT)" && cp -R Makefile README.md bin installer iso-common.nix iso-gui.nix iso.nix lib overlay root-payload.nix template "$(DESTDIR)$(PREFIX)/lib/wnix/"

uninstall:
	rm -f "$(DESTDIR)$(PREFIX)/bin/wnix"
	rm -rf "$(DESTDIR)$(PREFIX)/lib/wnix"
