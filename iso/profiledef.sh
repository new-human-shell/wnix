#!/usr/bin/env bash
# Adapted from omacom/omarchy-iso configs/profiledef.sh. See LICENSE.
# shellcheck disable=SC2034
iso_name="wnix"
iso_label="WNIX_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="new-human-shell"
iso_application="Wnix installer"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
buildmodes=('iso')
arch="x86_64"
bootmodes=('uefi.grub')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '5' '-b' '1M')
file_permissions=()
