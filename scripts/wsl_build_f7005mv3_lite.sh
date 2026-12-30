#!/usr/bin/env bash
# F7005MV3 Lite for PON bridging. No automatic bridge, VLAN or line settings.
# From PowerShell: wsl -u root -- bash scripts/wsl_build_f7005mv3_lite.sh
# Output: firmware/lite/. See wsl_build_common.sh for build options.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/wsl_build_common.sh"

# Check both Kconfig's dependency resolution and what made it into the image.
check_lite_packages() {
  local pkg
  local -a legacy=(kmod-zte-npu kmod-zte-fnoffload kmod-zte-direct-ge kmod-zte-npu-pon)
  local -a nnp=(kmod-nnp nnp-firmware)
  local -a required=("${legacy[@]}") excluded=("${nnp[@]}")
  # Use the source tree to select the expected driver, not the result under test.
  if [ -f "${BUILD_DIR:?}/package/kernel/nnp/Makefile" ]; then
    required=("${nnp[@]}")
    excluded=("${legacy[@]}")
  fi
  for pkg in base-files fwtool mtd ubi-utils nand-utils zte-core "${required[@]}" zte-pon-tools \
      ip-bridge netifd firewall4 dropbear uhttpd luci-mod-network luci-app-firewall \
      luci-app-zte-pon fwupdate luci-app-fwupdate; do
    grep -Fxq "$pkg" <<< "$1" || zwrt_die "F7005MV3 Lite is missing $pkg"
  done
  for pkg in "${excluded[@]}" samba4-server samba4-libs autosamba vsftpd openvpn-openssl openvpn-easy-rsa \
      wireguard-tools luci-proto-wireguard luci-app-flowproxy luci-app-prism luci-app-lumen \
      zte-audit ddns-scripts miniupnpd-nftables vlmcsd luci-app-wol luci-app-diskman \
      luci-app-filetransfer luci-app-cifs-mount luci-app-zte-sqm sqm-npu-policy npu-qos \
      zmesh zmesh-agent zte-fttrd; do
    if grep -Fxq "$pkg" <<< "$1"; then
      zwrt_die "Unexpected package in F7005MV3 Lite: $pkg"
    fi
  done
}

build_lite() {
  cd "${BUILD_DIR:?}"
  grep -qx 'config ZTE_F7005MV3_LITE' target/linux/zte/image/Config.in ||
    zwrt_die "This source predates F7005MV3 Lite. Use an updated ZWRT-Mod next."

  # The read-only root identifies this edition for fwupdate, even after a
  # configuration restore. Do not inherit the Full overlay on a reused tree.
  rm -rf files package/luci-theme-winbox
  mkdir -p files/etc
  printf 'lite\n' > files/etc/zwrt-edition
  rm -rf build_dir/target-*/linux-*/base-files bin/targets/*/*/packages/base-files*.apk

  echo "[*] Updating & installing feeds"
  ./scripts/feeds update -a
  rm -rf package/feeds
  ./scripts/feeds install -a

  echo "[*] Configuring zte_f7005mv3 Lite"
  cat > .config <<'EOF'
CONFIG_TARGET_zte=y
CONFIG_TARGET_zte_zx279133=y
CONFIG_TARGET_zte_zx279133_DEVICE_zte_f7005mv3=y
CONFIG_ZTE_F7005MV3_LITE=y
# CONFIG_TARGET_ROOTFS_INITRAMFS is not set
CONFIG_TARGET_SQUASHFS_BLOCK_SIZE=1024
CONFIG_DEVEL=y
CONFIG_CCACHE=y

CONFIG_PACKAGE_luci-ssl-openssl=y
CONFIG_PACKAGE_luci-app-fwupdate=y
CONFIG_PACKAGE_luci-i18n-fwupdate-zh-cn=y
CONFIG_PACKAGE_zram-swap=y

# Allow the selected data path to retain its kernel dependencies.
# CONFIG_PACKAGE_luci-app-zte-sqm is not set
# CONFIG_PACKAGE_luci-i18n-zte-sqm-zh-cn is not set
# CONFIG_PACKAGE_sqm-npu-policy is not set
# CONFIG_PACKAGE_npu-qos is not set
# CONFIG_PACKAGE_wireguard-tools is not set
# CONFIG_PACKAGE_luci-proto-wireguard is not set
# CONFIG_PACKAGE_luci-theme-design is not set
# CONFIG_PACKAGE_cpufreq is not set
# CONFIG_PACKAGE_luci-app-cpufreq is not set
# CONFIG_PACKAGE_luci-i18n-cpufreq-zh-cn is not set
# CONFIG_PACKAGE_kmod-usb-storage is not set
# CONFIG_PACKAGE_kmod-usb-storage-uas is not set
# CONFIG_PACKAGE_kmod-loop is not set
EOF
  make defconfig
  grep -qx 'CONFIG_ZTE_F7005MV3_LITE=y' .config || zwrt_die "F7005MV3 Lite profile not selected"
  check_lite_packages "$(sed -n 's/^CONFIG_PACKAGE_\(.*\)=y$/\1/p' .config)"
  zwrt_security_check
  rm -f "$ZWRT_OUT_SUBDIR"/*f7005mv3*

  echo "[*] Downloading sources & building (-j$JOBS)"
  make download -j"$JOBS"
  (set +o pipefail; yes "" | make -j"$JOBS") || make -j"$JOBS" < /dev/null
}

collect_lite() {
  grep -qx lite "$BUILD_DIR"/build_dir/target-*/root-zte/etc/zwrt-edition ||
    zwrt_die "F7005MV3 Lite edition marker missing from the rootfs"
  check_lite_packages "$(awk '{print $1}' "$BUILD_DIR/$ZWRT_OUT_SUBDIR"/*-zte_f7005mv3.manifest)"
  zwrt_collect lite '*-zte_f7005mv3-squashfs-sysupgrade.bin' zwrt-zte-zx279133-zte_f7005mv3-lite-squashfs-sysupgrade.bin
  zwrt_collect lite '*-zte_f7005mv3.manifest'               zwrt-zte-zx279133-zte_f7005mv3-lite.manifest
  zwrt_finish_collect lite
}

[ "${BASH_SOURCE[0]}" != "$0" ] || zwrt_main build_f7005mv3_lite.log build_lite collect_lite
