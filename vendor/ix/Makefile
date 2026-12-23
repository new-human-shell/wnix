MAKEFLAGS += -s

.PHONY: installer iso
universal tiny network conveniences qemu-tiny qemu-network qemu-universal qemu-conveniences \
plan get update again run chroot installer iso clean distclean &:
	@args=$$(bin/goals $(MAKECMDGOALS)) || exit; set -- $$args; level=$${2-}; bin/mk "$${#level}" "$$1"

.PHONY: db db-run
db:
	@printf '%s\n' '{"version":1,"kind":"launch","target":"db-run","title":"ix","notes":"# ix\n\nLaunch boots the smallest ix in QEMU in an xterm window. The first launch builds Linux and the userspace before opening the guest console. The ordered package recipe is `logos`. Run `make plan tiny` to inspect this tier or `make plan conveniences` to inspect the complete system. The `xp` repository turns the staged system into install media."}'

db-run:
	@xterm -class ix -T ix -e "$(MAKE)" --no-print-directory qemu-tiny
