# Wnix

Work from master. Run `make test`, `make iso` and `make smoke` on x86-64
Arch or Omarchy. Run `SHARED=1 make smoke` after storage changes and
`PLAIN=1 WIFI=1 make smoke` after networking changes. Use disposable VM
disks and private firmware variables. Never target the host's disks.

The top-level Makefile owns this image. The bootable live environment is
under iso/ and live/. Keep live packages out of the installed ix tree.
Keep vendor/ix/logos at twelve ports and stage only system/bin and
system/etc on top of ix. Never import personal profiles, keys or tokens.

Preserve the upstream Omarchy tree under omarchy/ as optional source.
The installed roadmap is system/etc/wnix/TODO.md and is visible with
`lord todo`. Update the installer, roadmap, tests and README together
when a saved preference becomes runnable.
