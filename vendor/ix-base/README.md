# Standalone ix on the Wnix USB

The source under `vendor/ix` builds the twelve ports once. After the build,
`tools/ix-base` assembles a second tree from their individual outputs and
the matching rebuild seeds. It restores the standalone init, Wi-Fi client,
installer recipes and xp. The two roots never share installed preferences.

`recipes` contains differences from the common source, taken from the local
ix branch based on 204060931. The standalone xp snapshot is based on
2d5efe989. Its minimal installer also checks unique labels and stages
the label-aware initrd.
This private copy includes the standalone USB label-based boot and storage
changes. Its obsolete GRUB menu editor has been removed. Its installer runs from
`/opt/ix-base/lib/xp`. It owns `/EFI/ix` and `loader/entries/ix.conf`.
The Wnix installer uses a different xp tree and owns `/EFI/WnixOS`.
Neither a sibling ix repository nor a sibling xp checkout is required.

## Test both systems together

Run `python3 tests/ix_base.py` after `make iso`. Use
`IX_PLAIN=1 python3 tests/ix_base.py` for an unencrypted Btrfs target.
The test uses a disposable QEMU disk and private UEFI variables. It installs
Wnix, checks that ix refuses the populated root, installs ix on a second
partition and verifies that both systems still boot. The default test also
checks that the original LUKS2 header remains unchanged.
