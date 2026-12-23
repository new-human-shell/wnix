# ix

- Use master for new repositories and as the pull request base. Run `git init` without a branch flag.
- `logos` orders the ports. The length of each system name selects a prefix. Keep name validation in `bin/goals` and compute the count in the Makefile. `conveniences` ends with `sys/xp`.
- Keep the short README intact. Document installer commands and extensions in `src/sys/xp/README`. Preserve the recipes and seed data under `/src/ix` so a running ix can rebuild itself.
- `xp` owns the host and live interfaces, disk operations, initramfs and EFI registration. Stage its current scripts at install time, even on a cached build. Pass an absolute `XP_SOURCE` to xp when ix has staged the tree. This avoids a second prepare that would replace `mnt`.
- For installer and ISO builds, lock the ix checkout directory exclusively while replacing `mnt` and share the lock while reading it. When xp calls `make conveniences`, xp already holds the exclusive lock.
- Only installed boots start Codex automatically. Keep RAM boots and chroots interactive. Never seed credentials in the image.
- Run `tests/installer` with the sibling xp checkout. After `make iso`, run `tests/iso` using disposable disks and a private copy of EFI variables. Preserve existing ESP contents and the boot order.
