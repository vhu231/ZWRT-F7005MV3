# ZWRT-F7005MV3 — ZTE ZXHN F7005MV3 免拆一键备份与 ZWRT 刷机工具包

基于 [fxfall/ZWRT](https://github.com/fxfall/ZWRT)（ImmortalWrt `25.12-SNAPSHOT` + **Linux 7.3** + **ZFP V4.0 全栈硬件加速**），面向 **中国移动 ZTE ZXHN F7005MV3（HW V3.0，`vid=5`，ZX279133，256 MiB SPI-NAND，无 Wi-Fi 光猫）** 打造的**免拆机纯 Telnet 自动化全分区备份 + 两阶段安全刷机套件**，统一内置 **高大全版（不含 iStore）** 预编译固件与阶段 1 过渡 `initramfs.itb`。

> 📦 **固件更新位置**　正式版固件在 **[ZWRT-Mod 的 Releases](https://github.com/vhu231/ZWRT-Mod/releases)** 发布（源码也在那里），并同步到本仓库的 [Releases](https://github.com/vhu231/ZWRT-F7005MV3/releases) 和 [`firmware/`](firmware) 目录，两边是同一份文件。`firmware/` 里现在是 [`v2026.12.22-9b4cc0b9ba`](https://github.com/vhu231/ZWRT-F7005MV3/releases/tag/v2026.12.22-9b4cc0b9ba)（Linux 7.3.10），更新内容和升级注意事项见[更新日志](changelog/v2026.12.22-9b4cc0b9ba.md)（所有版本在 [`changelog/`](changelog)），实测情况见[下文](#3-当前版本实测情况)。

> **12 月 30 日测试版**　[Full 29.36 MiB / Lite 15.33 MiB](https://github.com/vhu231/ZWRT-F7005MV3/releases/tag/v2026.12.30-be86e0b9d7)，均未实机验证。Lite 用于手动配置光桥后由下级路由器拨号。限已安装 ZWRT、板名为 `zte,f7005mv3` 的移动版。切换版本类型前请看[验包记录和升级步骤](changelog/v2026.12.30-be86e0b9d7.md)。

> ⚠️ **仅限中国移动 ZTE ZXHN F7005MV3（`vid=5`，原厂 `kernel1/2` 各 40 MiB，ZWRT `kernel @ 0x00700000` + `ubi @ 0x01700000`）使用！严禁跨机型（如 G7615AV5 / F7005TV3）刷写！**

---

## 一、固件规格与分区架构

### 1. 249 MiB 超大 5 分区架构

F7005MV3 仅保留开头 7 MiB 原厂只读区（`u-boot` 3M / `others` 2M / `parameter tags` 2M），回收原厂 `wlan + usercfg + middle + kernel1/2 + osgi1/2 + plugin_data` 共 **249 MiB** 连续空间：

| MTD 节点 | 分区名 | 起始偏移 | 大小 | 属性 | 说明 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `mtd0` | `u-boot` | `0x00000000` | `3 MiB` | 只读 | 原厂 133s 加密 U-Boot；env 位于 `0x280000`（128 KiB） |
| `mtd1` | `others` | `0x00300000` | `2 MiB` | 只读 | 原厂启动元数据（前 4 KiB 保留不动，尾部 256 KiB `@ 0x4C0000` 顺带写入 `bootweb` 救砖） |
| `mtd2` | `parameter tags` | `0x00500000` | `2 MiB` | 只读 | 出厂唯一 MAC / SN / LOID 与 `GN28L96/GN28L97` 光校准表 |
| `mtd3` | `kernel` | `0x00700000` | `16 MiB` | 读写 | ZWRT FIT 内核（含内置 DTB） |
| `mtd4` | `ubi` | `0x01700000` | `233 MiB` | 读写 (UBI) | `ubi0:rootfs` + `ubi0:rootfs_data`（`/overlay` 剩余 **170~190 MiB**） |

### 2. 选择固件版本

**Lite（桥接精简版，待实机验证）** 适合把光口业务桥接到 LAN、由下级路由器拨号的场景。保留 PON 管理、D-13 硬件光桥、ZFP 转发、LuCI、SSH、防火墙、网络设置、`sysupgrade` 和在线更新。桥接端口、VLAN 和光口参数仍需按实际线路配置。硬件转发是否生效取决于线路和桥接配置。

Lite 不带 NAS、USB 存储、FTP、OpenVPN、Prism、FlowProxy、Lumen、行为审计、DDNS、UPnP、SQM 管理服务及对应页面。WireGuard 命令行工具和 LuCI 协议页也已移除。硬件卸载驱动 `kmod-zte-fnoffload` 依赖 `kmod-wireguard`，因此保留这个内核模块。Lite 使用 Bootstrap 主题，不加载 Full 的首启调优脚本。

一键刷机仍使用 Full。已运行 ZWRT 的机器可在 LuCI「系统 → 备份与升级」手动选择同机型的 Lite 镜像。切换 Full 和 Lite 前请备份配置，单独记下 PON 参数，切换时取消「保留配置」。在线更新只查找同版本类型的镜像。下方实测结果仅适用于表中指明的 Full 版本。

[当前 Lite 测试版](https://github.com/vhu231/ZWRT-F7005MV3/releases/tag/v2026.12.30-be86e0b9d7) 仅通过 Releases 提供，`firmware/` 和一键刷机工具仍用正式版 Full。12 月 22 日的旧版更新程序无法识别这批包的命名格式，首次升级需手动选择。后续要在新版更新页看到测试版，请开启「包含测试版」。

**Full（完整版）**

- **底层与光口**：NPU ZFP V4.0 线速硬件转发、原生 10G XG-PON / GPON / 10G-EPON（`GN28L96`/`GN28L97` 校准）、1× 2.5G (`RTL8221B`) + 3× 1G、NPU Smart SQM v5、BTTL SEC 硬件加密、**SquashFS 1 MiB XZ 大块字典压缩**（节省约 8%~12% 闪存占用）、ZRAM 内存压缩、TCP BBR
- **主题与界面**：`luci-theme-argon` + `luci-i18n-argon-config-zh-cn` + `luci-theme-design`（含内置明暗模式配置）
- **ZWRT 专属插件**：`luci-app-zte-pon`、`luci-app-zte-sqm`、`luci-app-zte-iptv`（含单线复用一键预设）、`luci-app-prism`、`luci-app-flowproxy`、`luci-app-fwupdate`、`luci-app-zte-audit`（NPU 行为审计）、`luci-app-lumen`（轻量网关）。本机没有 Wi-Fi，固件不含 Mesh 和 FTTR 主光猫功能
- **实用管理与远程服务**：`luci-app-cpufreq`（CPU 调频）、`luci-app-ramfree`（一键释放内存）、`luci-app-openvpn-server`（`openvpn-openssl` + `openvpn-easy-rsa`，直通 ZWRT `kmod-npu-tun` NPU XDP 硬件加速 TUN + `kmod-crypto-chacha20poly1305`）、`luci-app-diskman`、`luci-app-samba4`、`luci-app-cifs-mount`、`luci-app-vsftpd`（FTP 共享）、`luci-app-filetransfer`、`luci-app-vlmcsd`（KMS 激活）、`luci-app-ttyd`、`luci-app-ddns`、`luci-app-upnp`、`luci-app-wol`
- **双 USB 存储与工具**：USB 3.0 + USB 2.0 驱动、`ext4` / `exFAT` / `NTFS3` / `FAT` / `CIFS`、`automount` 自动挂载 + `autosamba` 自动共享、`bash` / `unzip` / `coreutils-timeout` / `curl` / `htop` / `iperf3` / `nano` / `ss` / `lsblk` / `blkid` / `openssh-sftp-server`
- **首启系统与防火墙调优**（`files/etc/uci-defaults/95-zwrt-f7005mv3-tuning` + `nftables`，只在全新首次启动时设置一次，保留配置升级不改动已有设置）：
  - **ZRAM 算法锁定 `lzo-rle`**：避免 `/etc/init.d/zram` 回退为旧版 `lzo`（Linux 7.3 内核自动按双核 A53 分配每核压缩流）；
  - **LAN 组播 `notrack` 免连接跟踪**：对 `br-lan` 上的高频泛洪 SSDP（`239.255.255.250:1900`）、Windows WSD（`239.255.255.250:3702` / `ff02::c:3702`）及 mDNS（`224.0.0.251:5353` / `ff02::fb:5353`）免除连接跟踪，避免污染 `nf_conntrack` 与 NPU `fnoffload` ZCAM 表，且不影响 WAN 侧 IPTV 组播；
  - **国内高可用 NTP + 局域网 `UDP/123` 透明校准**：启用本机 NTP 服务端并将 LAN 内设备的 `UDP/123` 请求透明重定向至本机；

Full 与 Lite 都使用 ZWRT-Mod 的软件包和编译前安全检查，发现未处理的已知漏洞会停止编译。**当前发布的 `v2026.12.22-9b4cc0b9ba` 早于这项改动**，里面的 `busybox`、`ppp`、`samba4` 等还是旧版本，缺少一些安全补丁。

### 3. 当前版本实测情况

`v2026.12.22-9b4cc0b9ba`，在接华为 XG-PON OLT 的 F7005MV3 上测试：

| 项目 | 结果 |
| :--- | :--- |
| 保留配置在线升级 | 通过，没有内核告警。从 `v2026.12.22-689ef5ed57` 升级 1 台，配置不变；从 `v2026.12.18-116744a71e` 升级 3 台，业务流条数和升级前一样，`pon` 配置会自动更新 |
| O5 注册和业务流 | 通过 |
| 升级后第一次开机恢复业务 | 40～44 秒；OLT 要求光猫重启时也是约 44 秒（上一版 110 秒，那时光猫只应答、不执行） |
| 光功率、同一 PON 口的 ONU 列表、OLT 校时 | 通过 |
| VLAN 桥接走硬件转发 | 通过，收发方向的硬件计数都在增加；没有测速 |
| 不保留配置升级、用本版的过渡 `initramfs` 免拆刷机 | **未验证** |
| GPON、XGS-PON、EPON，其他厂家的 OLT，吞吐 | **本版未验证** |

---

## 二、一键免拆部署教程（支持多台批量连续刷机）

### 第 1 步：工具包清单（开箱即用）
确保本机已安装 **Python 3** 和 Windows 自带 **OpenSSH (`ssh`)**，目录内已包含全部文件：
- `tools\zteOnu.exe`（支持 2024–2026 `webFac` V1/V2/V3 协议自动开 Telnet）
- `tools\mtd_flash_aarch64`（静态 ARM64 坏块安全烧录器，写入前全块坏块扫描 + 逐块回读比对）
- `tools\bootweb-f7005.img`（`bootweb 2026.12.01` 网页救砖程序，自动校验 U-Boot 指纹后写入 `others` 尾部 `0x4C0000`）
- `firmware\zwrt-zte-zx279133-zte_f7005mv3-initramfs.itb`（阶段 1 过渡内存镜像）
- `firmware\zwrt-zte-zx279133-zte_f7005mv3-squashfs-sysupgrade.bin`（高大全正式固件）

### 第 2 步：电脑网卡前置设置（**必做前提**，批量刷多台只需设置一次）
以**管理员身份**打开 PowerShell，将直连光猫的网卡（示例为 `以太网 2`，请替换为你的实际网卡名）修改物理 MAC 为 `000729553557`，并设置静态 IP `192.168.1.100 / 255.255.255.0`：

```powershell
# 1. 修改直连网卡物理 MAC（中兴 webFac 校验要求）
Set-NetAdapterAdvancedProperty -Name "以太网 2" -RegistryKeyword "NetworkAddress" -RegistryValue "000729553557"
Restart-NetAdapter -Name "以太网 2"

# 2. 设置静态 IP（单网卡环境，带网关 192.168.1.1）
netsh interface ip set address "以太网 2" static 192.168.1.100 255.255.255.0 192.168.1.1

# 注意：如果你的电脑还有另一张网卡（如主网）下也存在 192.168.1.1，
# 请省略末尾网关参数，避免默认路由冲突：
# netsh interface ip set address "以太网 2" static 192.168.1.100 255.255.255.0
```

### 第 3 步：连接光猫并一键刷机（多台直接依次换线重复本步）
1. **拔掉光猫光纤**，接通电源，网线直连电脑与光猫 **千兆 LAN2 / LAN3 / LAN4 口**。
   > ⚠️ **网口提示**：进入内存引导（`initramfs`）阶段插 2.5G 口（`lan1`）可能会短暂闪断，**刷机全程请优先插千兆 LAN2 / LAN3 / LAN4 口**。
2. 等待光猫完全启动（约 40 秒），双击运行 **`一键刷机_F7005MV3.bat`**，按回车确认即可。
3. 脚本将全自动完成以下 4 阶段安全闭环（全程约 5~6 分钟，**期间切勿断电或拔网线**）：
   - **自动开 Telnet**：调用 V3 版 `zteOnu.exe`（移动版 `webFac` 走 **80 端口**，默认超密 `CMCCAdmin / aDm8H%MdA`）；若该机此前已固化 `root / Zte521` Telnet 则自动回退直连；
   - **阶段 0（强制全分区备份）**：16 MiB 分块备份 `mtd1`~`mtd11`（完整 256 MiB + `setmac show` + `env.orig.bin` + 原厂 U-Boot `env` 解析）至 `backups\F7005MV3_<SN>_<MAC>_<时间戳>\`，**逐块双向哈希校验**；
   - **阶段 1（原厂 Telnet 内，零变砖风险窗口）**：
     - 严格校验 F7005MV3 原厂分区表（`mtd7=kernel1 40 MiB @ 0x01700000`、`mtd8=kernel2 40 MiB @ 0x03f00000`）；
     - **顺带写入 `bootweb` 网页救砖**：校验本机 U-Boot 指纹（`mtd1[0:0x20000]` SHA-256 匹配 N19/N22 白名单）且 `mtd2 (others)` 尾部 256 KiB 为空或旧版 bootweb 时，自动将 `tools\bootweb-f7005.img` 写入 `/dev/mtd2 @ 0x1c0000`（绝对偏移 `0x4C0000`）并回读校验（若指纹不匹配或尾部有坏块则自动安全跳过，不影响 ZWRT 刷机）；
     - 自动识别当前运行槽位（`rootfs1` / `rootfs2`），选择**空闲**内核槽（`mtd8` 或 `mtd7`），用静态 `mtd_flash_aarch64` 进行写入前全块坏块扫描，遇出厂坏块自动顺延至连续干净区间并写入 `initramfs.itb` + 逐字节回读校验；
     - 仅更新 `/dev/mtd1 @ 0x280000` 单个 128 KiB U-Boot env 块（校验原 CRC32、设置 `initrd_high=0x8f800000` 与 `bootweb` 变量、写入四段安全回退 `bootcmd`：`bootweb` → 正式内核 `0x700000` → 过渡 `initramfs` → 原厂 `zxboot`），回读校验通过后重启进入 ZWRT 内存版；
   - **阶段 2（ZWRT 内存版 SSH 内）**：校验机型 `zte,f7005mv3` 与 5 分区表（`mtd3=kernel 16M`、`mtd4=ubi 233M`），上传高大全 `squashfs-sysupgrade.bin` 并校验 SHA-256，执行 `ubidetach -m 4; ubiformat /dev/mtd4 -y && sysupgrade -n /tmp/sysupgrade.bin`；
   - **阶段 3（正式版自动验收）**：等待重启上线，自动核验 `/etc/os-release`、`/proc/mtd`、`/overlay` 空间、`zte-ponctl ddm` 与 `zwrt-ppu-selftest --quick`。

### 第 4 步：刷机完成与网卡恢复
- 刷完后浏览器访问 **`http://192.168.1.1`**（用户名 `root`，默认无密码）。
- 全部机器刷完后，恢复电脑网卡原 MAC 与 DHCP：
  ```powershell
  Remove-NetAdapterAdvancedProperty -Name "以太网 2" -RegistryKeyword "NetworkAddress"
  Restart-NetAdapter -Name "以太网 2"
  netsh interface ip set address "以太网 2" dhcp
  ```

---

## 三、bootweb 网页救砖与常见问题

### 日常免拆救砖（已随一键刷机自动安装）
如果以后折腾固件或配置异常导致无法开机：
1. 电脑网线直连光猫千兆口，将电脑静态 IP 设为 **`192.168.9.2 / 255.255.255.0`**；
2. 光猫上电瞬间（LAN 灯亮起时）**按住 Reset 键 3~4 秒**后松开；
3. 浏览器打开 **`http://192.168.9.1`**，直接上传本仓库的 `firmware\zwrt-zte-zx279133-zte_f7005mv3-squashfs-sysupgrade.bin` 点击确认刷入并重启即可救回（无需拆机接 TTL）。

### 进阶用法

- **不想安装 bootweb**（跳过 `others` 尾部写入）：
  ```powershell
  python scripts\flash_f7005mv3.py --bind-ip 192.168.1.100 --no-bootweb
  ```

- **自定义超管密码**（若某台不是 `CMCCAdmin / aDm8H%MdA`）：
  ```powershell
  python scripts\flash_f7005mv3.py --bind-ip 192.168.1.100 --web-user <账号> --web-pass <密码>
  ```
- **已开启 Telnet 直接刷机**（跳过 `zteOnu.exe`）：
  ```powershell
  python scripts\flash_f7005mv3.py --bind-ip 192.168.1.100 --telnet-user root --telnet-pass Zte521
  ```
- **仅备份全分区不刷机**：双击运行 `仅备份全分区_F7005MV3.bat`。
- **已有 `bootweb` 或已刷 ZWRT 的 F7005MV3 升级**：无需跑本一键脚本，直接把 `firmware\zwrt-zte-zx279133-zte_f7005mv3-squashfs-sysupgrade.bin` 上传到 LuCI「系统 → 备份与升级」或 `bootweb` 页面刷写即可。
  - 从 `v2026.12.18-116744a71e` 或更早的版本升级时，建议不保留配置，升级后重新设置；升级前先记下 PON 页面里的 SN、LOID 和密码，并备份配置。
  - 新版的 PON 发光总开关默认是**开**：不保留配置升级后，先拔掉光纤，核对 SN 和 PON 模式后再接上。
- **在 WSL 从源码复现编译**（Debian / Ubuntu 均可）：
  ```powershell
  wsl -u root -- bash scripts/wsl_build_f7005mv3.sh        # 编译阶段 1 过渡 initramfs.itb → firmware\
  wsl -u root -- bash scripts/wsl_build_f7005mv3_full.sh   # 编译高大全正式固件（无 iStore）→ firmware\
  wsl -u root -- bash scripts/wsl_build_f7005mv3_lite.sh   # 编译桥接精简版 → firmware\lite\
  ```
  Lite 需要包含 `CONFIG_ZTE_F7005MV3_LITE` 的 ZWRT-Mod 源码。脚本在 `firmware\lite\` 中生成 `zwrt-zte-zx279133-zte_f7005mv3-lite-squashfs-sysupgrade.bin`、对应的 `.manifest` 包清单和 `sha256sums`。这条命令不会替换一键刷机使用的 Full 固件。

  可选环境变量：`ZWRT_SRC`、`BUILD_DIR`、`BUILD_USER`、`JOBS`、`SKIP_DEPS=1`，详见 `scripts/wsl_build_common.sh`。
- **极端情况 TTL 救回原厂**（3.3V USB-TTL，`115200 8N1`，严禁接 VCC，上电中断进 U-Boot）：
  ```text
  setenv bootcmd 'zxboot'
  setenv mtdparts 'mtdparts=spi-nand0:256m@0x0(whole flash),3m@0x0(u-boot),2m@0x300000(others),2m@0x500000(parameter tags),2m@0x700000(wlan),8m@0x900000(usercfg),6m@0x1100000(middle),40m@0x1700000(kernel1),40m@0x3f00000(kernel2),50m@0x6700000(osgi1),50m@0x9900000(osgi2),53m@0xcb00000(plugin_data),40m@0x1700000(rootfs1),40m@0x3f00000(rootfs2),'
  saveenv
  reset
  ```

---

## 致谢与许可证

- [vhu231/ZWRT-Mod](https://github.com/vhu231/ZWRT-Mod) — 本固件的源码（`fxfall/ZWRT` 的修改版）
- [fxfall/ZWRT](https://github.com/fxfall/ZWRT) — ZX279133 / ZX279132 平台与 ZFP V4.0 硬件加速底座
- [Septrum101/zteOnu](https://github.com/Septrum101/zteOnu) — 中兴光猫 `webFac` V3 开 Telnet 工具
- [traceless/zte133-flash](https://github.com/traceless/zte133-flash) - ZTE ZXHN F7005MV3 — ImmortalWrt 免拆刷机

本项目原创脚本与文档采用 [MIT License](LICENSE) 开源；预编译固件及第三方组件遵循各自上游开源许可证。
