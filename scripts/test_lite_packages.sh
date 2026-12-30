#!/usr/bin/env bash
# Exercise the same checker used after defconfig and after collecting the manifest.
set -euo pipefail
. "$(dirname "$0")/wsl_build_f7005mv3_lite.sh"
work=$(mktemp -d)
trap 'rm -f "$work/package/kernel/nnp/Makefile"; rmdir "$work/package/kernel/nnp" "$work/package/kernel" "$work/package" "$work"' EXIT
mkdir -p "$work/package/kernel/nnp"
BUILD_DIR=$work
common=(base-files fwtool mtd ubi-utils nand-utils zte-core zte-pon-tools
  ip-bridge netifd firewall4 dropbear uhttpd luci-mod-network luci-app-firewall
  luci-app-zte-pon fwupdate luci-app-fwupdate)
legacy=(kmod-zte-npu kmod-zte-fnoffload kmod-zte-direct-ge kmod-zte-npu-pon)
nnp=(kmod-nnp nnp-firmware)
check_all() {
  local drop
  local -a packages=("$@")
  check_lite_packages "$(printf '%s\n' "${packages[@]}")"
  for drop in "${!packages[@]}"; do
    local -a incomplete=("${packages[@]}")
    unset 'incomplete[drop]'
    if (check_lite_packages "$(printf '%s\n' "${incomplete[@]}")") >/dev/null 2>&1; then
      echo "accepted missing ${packages[drop]}" >&2
      return 1
    fi
  done
  for extra in samba4-server wireguard-tools sqm-npu-policy zte-fttrd zmesh "${excluded_pkgs[@]}"; do
    if (check_lite_packages "$(printf '%s\n' "${packages[@]}" "$extra")") >/dev/null 2>&1; then
      echo "accepted unexpected $extra" >&2
      return 1
    fi
  done
}
excluded_pkgs=("${nnp[@]}")
check_all "${common[@]}" "${legacy[@]}"
touch "$work/package/kernel/nnp/Makefile"
excluded_pkgs=("${legacy[@]}")
check_all "${common[@]}" "${nnp[@]}"
echo "PASS F7005MV3 Lite package checks for both source trees"
