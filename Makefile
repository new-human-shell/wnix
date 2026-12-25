.DEFAULT_GOAL := iso
.PHONY: iso root test smoke try clean
export JOBS ?= $(shell nproc)

iso:
	@mkdir -p build
	@flock build/lock tools/build iso

root:
	@mkdir -p build
	@flock build/lock tools/build root

test:
	python3 -B -m unittest discover -s live
	python3 -B -m unittest discover -s vendor/xp/tests
	grub-script-check iso/grub/grub.cfg
	@for file in tools/build tools/build-cinnamon tools/cinnamon-boot tools/configure-cinnamon tools/ix-base \
	    tools/cinnamon/desktop-pkg tools/cinnamon/ix-command tools/cinnamon/install-voxtype tools/cinnamon/install-talk live/cinnamon-user; do bash -n "$$file" || exit 1; done
	@for file in system/bin/*; do sh -n "$$file" || exit 1; done
	@for file in system/tests/catalog system/tests/*.test; do [ ! -x "$$file" ] || "$$file" || exit 1; done

smoke:
	python3 tests/boot.py wnix.iso

try:
	@test -s wnix.iso || $(MAKE) iso
	PLAIN=1 python3 tests/boot.py --try wnix.iso

clean:
	@mkdir -p build
	@flock build/lock tools/build clean
