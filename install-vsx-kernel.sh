#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO_DIR=${REPO_DIR:-$SCRIPT_DIR}
BRANCH=${BRANCH:-}
BUILD_DIR=${BUILD_DIR:-/tmp/vsx-kernel-build}
JOBS=${JOBS:-}
LTO_JOBS=${LTO_JOBS:-}
YES=1
NO_INITRAMFS=0
NO_BOOTLOADER=1
BOOTLOADER_ONLY=0
NO_BACKUP=0
BRANCH_EXPLICIT=0
CLEAN=0
BACKUP_DIR=${BACKUP_DIR:-/var/backups/vsx-kernel}
BACKUP_PATH=""
ARGS=("$@")

SUPPORTED_IDS=(
  arch visnux visnux-linux manjaro endeavouros artix blackarch parabola hyperbola kaos
  debian ubuntu linuxmint lmde pop elementary zorin kali parrot raspbian
  devuan mx antix deepin linuxlite peppermint fedora rhel centos rocky
  almalinux oraclelinux nobara ultramarine qubes openeuler opensuse-leap
  opensuse-tumbleweed sles sled suse alpine chimera void gentoo funtoo
  solus slackware crux nixos bedrock
)

usage() {
  printf '%s\n' \
    'Usage: install-vsx-kernel.sh [options]' \
    '' \
    'Options:' \
    '  --branch NAME      Build a branch config: 7.3.6-stable, hardened-vsx, 7.3.6-vsx-bloat, main' \
    '  --repo PATH        VSX kernel repo path, default: script directory' \
    '  --build-dir PATH   Source/build directory, default: /tmp/vsx-kernel-build' \
    '  --clean            Extract source again instead of reusing cached objects' \
    '  --jobs N           Parallel build jobs, default: auto based on RAM' \
    '  --lto-jobs N       ThinLTO jobs, default: auto based on RAM' \
    '  --yes              Skip confirmation (default)' \
    '  --ask              Ask for confirmation before installing' \
    '  --no-initramfs     Do not generate an initramfs' \
    '  --bt-install       Write/update the bootloader entry (off by default)' \
    '  --bootloader-only  Only write the bootloader entry, do not build/install' \
    '  --no-bootloader    Do not write bootloader config (default)' \
    '  --no-backup        Do not back up existing boot files' \
    '  --backup-dir PATH  Backup directory, default: /var/backups/vsx-kernel' \
    '  -h, --help         Show this help' \
    ''
  printf 'Recognized distro IDs: %s\n' "${SUPPORTED_IDS[*]}"
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

warn() {
  printf 'warning: %s\n' "$*" >&2
}

choose_default_jobs() {
  local cpus mem_kib=0 limit_bytes="" limit_kib mem_mib jobs lto key value

  cpus=$(nproc 2>/dev/null || printf '1')
  while read -r key value _; do
    if [[ $key == MemAvailable: ]]; then
      mem_kib=${value:-0}
      break
    fi
  done < /proc/meminfo

  if [[ -r /sys/fs/cgroup/memory.max ]]; then
    read -r limit_bytes < /sys/fs/cgroup/memory.max || true
    if [[ $limit_bytes =~ ^[0-9]+$ ]] && (( limit_bytes > 0 )); then
      limit_kib=$((limit_bytes / 1024))
      (( mem_kib > limit_kib )) && mem_kib=$limit_kib
    fi
  elif [[ -r /sys/fs/cgroup/memory/memory.limit_in_bytes ]]; then
    read -r limit_bytes < /sys/fs/cgroup/memory/memory.limit_in_bytes || true
    if [[ $limit_bytes =~ ^[0-9]+$ ]] && (( limit_bytes > 0 )); then
      limit_kib=$((limit_bytes / 1024))
      (( mem_kib > limit_kib )) && mem_kib=$limit_kib
    fi
  fi

  mem_mib=$((mem_kib / 1024))

  if (( mem_mib < 4096 )); then
    jobs=1
    lto=1
  elif (( mem_mib < 8192 )); then
    jobs=2
    lto=1
  elif (( mem_mib < 16384 )); then
    jobs=4
    lto=1
  else
    jobs=$cpus
    lto=2
  fi

  (( jobs > cpus )) && jobs=$cpus
  (( lto > jobs )) && lto=$jobs

  AUTO_JOBS=$jobs
  AUTO_LTO_JOBS=$lto
  AVAILABLE_MIB=$mem_mib
}

confirm() {
  if (( YES )); then
    return 0
  fi
  local reply
  printf '%s [y/N] ' "$1"
  read -r reply
  [[ $reply == y || $reply == Y || $reply == yes || $reply == YES ]]
}

detect_distro() {
  local id="" like="" pretty="" token family=""
  if [[ -r /etc/os-release ]]; then
    . /etc/os-release
    id=${ID:-unknown}
    like=${ID_LIKE:-}
    pretty=${PRETTY_NAME:-$id}
  elif [[ -r /usr/lib/os-release ]]; then
    . /usr/lib/os-release
    id=${ID:-unknown}
    like=${ID_LIKE:-}
    pretty=${PRETTY_NAME:-$id}
  else
    die 'cannot read /etc/os-release'
  fi

  DISTRO_ID=${id,,}
  DISTRO_LIKE=${like,,}
  DISTRO_PRETTY=${pretty:-$DISTRO_ID}

  for token in $DISTRO_ID $DISTRO_LIKE; do
    case "$token" in
      arch|visnux|visnux-linux|manjaro|endeavouros|artix|blackarch|parabola|hyperbola|kaos)
        family=arch
        ;;
      debian|ubuntu|linuxmint|lmde|pop|elementary|zorin|kali|parrot|raspbian|devuan|mx|antix|deepin|linuxlite|peppermint)
        family=debian
        ;;
      fedora|rhel|centos|rocky|almalinux|oraclelinux|nobara|ultramarine|qubes|openeuler)
        family=rhel
        ;;
      opensuse-leap|opensuse-tumbleweed|sles|sled|suse|opensuse)
        family=suse
        ;;
      alpine|chimera)
        family=apk
        ;;
      void)
        family=void
        ;;
      gentoo|funtoo)
        family=gentoo
        ;;
      solus)
        family=solus
        ;;
      slackware)
        family=slackware
        ;;
      crux)
        family=crux
        ;;
      nixos)
        family=nixos
        ;;
      bedrock)
        family=bedrock
        ;;
    esac
    [[ -n $family ]] && break
  done

  [[ -n $family ]] || die "unsupported distro: $DISTRO_PRETTY"
  DISTRO_FAMILY=$family

  case "$DISTRO_FAMILY" in
    nixos) die 'NixOS needs a nixos-rebuild kernel package, not a manual /boot install' ;;
    bedrock) die 'Bedrock Linux needs a strata-aware installer, not a manual /boot install' ;;
  esac
}

set_installer() {
  case "$DISTRO_FAMILY" in
    arch)
      INSTALLER=pacman
      PKG_INSTALL=(pacman -S --needed --noconfirm)
      DEP_PACKAGES=(base-devel bc clang lld llvm curl tar xz zstd cpio kmod mkinitcpio)
      ;;
    debian)
      INSTALLER=apt
      PKG_INSTALL=(apt-get install -y --no-install-recommends)
      DEP_PACKAGES=(bc clang lld llvm flex bison libelf-dev libssl-dev zstd xz-utils cpio kmod curl tar gzip findutils coreutils dracut)
      ;;
    rhel)
      INSTALLER=dnf
      PKG_INSTALL=(dnf install -y)
      DEP_PACKAGES=(bc clang lld llvm flex bison elfutils-libelf-devel openssl-devel zstd xz cpio kmod curl tar gzip findutils coreutils dracut)
      ;;
    suse)
      INSTALLER=zypper
      PKG_INSTALL=(zypper --non-interactive install -y)
      DEP_PACKAGES=(bc clang lld llvm flex bison libelf-devel libopenssl-devel zstd xz cpio kmod curl tar gzip findutils coreutils dracut)
      ;;
    apk)
      INSTALLER=apk
      PKG_INSTALL=(apk add --no-cache)
      DEP_PACKAGES=(bc clang lld llvm flex bison elfutils-dev openssl-dev zstd xz cpio kmod curl tar gzip findutils coreutils dracut)
      ;;
    void)
      INSTALLER=xbps
      PKG_INSTALL=(xbps-install -y)
      DEP_PACKAGES=(bc clang lld llvm flex bison elfutils-devel openssl-devel zstd xz cpio kmod curl tar gzip findutils coreutils dracut)
      ;;
    gentoo)
      INSTALLER=emerge
      PKG_INSTALL=(emerge --ask=n)
      DEP_PACKAGES=(sys-devel/bc sys-devel/clang sys-devel/lld sys-devel/llvm sys-devel/flex sys-devel/bison dev-libs/elfutils dev-libs/openssl app-arch/zstd app-arch/xz-utils sys-apps/cpio sys-apps/kmod net-misc/curl app-arch/tar app-arch/gzip sys-apps/findutils sys-apps/coreutils sys-kernel/dracut)
      ;;
    solus)
      INSTALLER=eopkg
      PKG_INSTALL=(eopkg install -y)
      DEP_PACKAGES=(bc clang lld llvm flex bison libelf-devel openssl-devel zstd xz cpio kmod curl tar gzip findutils coreutils dracut)
      ;;
    slackware)
      INSTALLER=slackpkg
      PKG_INSTALL=(slackpkg install)
      DEP_PACKAGES=(bc clang lld llvm flex bison elfutils openssl zstd xz cpio kmod curl tar gzip findutils coreutils)
      ;;
    crux)
      INSTALLER=prt-get
      PKG_INSTALL=(prt-get depinst)
      DEP_PACKAGES=(bc clang lld llvm flex bison elfutils openssl zstd xz cpio kmod curl tar gzip findutils coreutils)
      ;;
    *) die "no installer mapping for distro family: $DISTRO_FAMILY" ;;
  esac

  command -v "${PKG_INSTALL[0]}" >/dev/null 2>&1 || die "installer not found: ${PKG_INSTALL[0]}"
}

install_dependencies() {
  case "$DISTRO_FAMILY" in
    debian)
      apt-get update
      "${PKG_INSTALL[@]}" "${DEP_PACKAGES[@]}"
      ;;
    void)
      xbps-install -Suy
      "${PKG_INSTALL[@]}" "${DEP_PACKAGES[@]}"
      ;;
    slackware)
      slackpkg update
      "${PKG_INSTALL[@]}" "${DEP_PACKAGES[@]}"
      ;;
    crux)
      prt-get update
      "${PKG_INSTALL[@]}" "${DEP_PACKAGES[@]}"
      ;;
    *)
      "${PKG_INSTALL[@]}" "${DEP_PACKAGES[@]}"
      ;;
  esac
}

resolve_branch() {
  if [[ -n $BRANCH ]]; then
    printf '%s' "$BRANCH"
    return 0
  fi
  if git -C "$REPO_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "$REPO_DIR" rev-parse --abbrev-ref HEAD
  else
    printf '7.3.6-stable'
  fi
}

set_profile() {
  case "$BRANCH" in
    7.3.6-stable)
      KERNEL_VERSION=7.3.6
      KERNEL_RELEASE=7.3.6-vsx
      SOURCE_URL=https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.6.tar.xz
      SOURCE_SHA=8183d475a76a0faffa92d6cd500af421f589dfd0300a0f1060bb875e11d45723
      GENERIC_IMAGE=vmlinuz-vsx
      INITRD_PATH=/boot/initramfs-$KERNEL_RELEASE.img
      BOOTLOADER_ID=vsx-7.3.6
      ENTRY_TITLE='VSX 7.3.6'
      PRESET_FILE=vsx-kernel.preset
      PRESET_NAME=vsx-kernel
      ;;
    hardened-vsx)
      KERNEL_VERSION=7.3.6
      KERNEL_RELEASE=7.3.6-vsx-hardened
      SOURCE_URL=https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.6.tar.xz
      SOURCE_SHA=8183d475a76a0faffa92d6cd500af421f589dfd0300a0f1060bb875e11d45723
      GENERIC_IMAGE=vmlinuz-vsx-hardened
      INITRD_PATH=/boot/initramfs-$KERNEL_RELEASE.img
      BOOTLOADER_ID=vsx-7.3.6-hardened
      ENTRY_TITLE='VSX 7.3.6 Hardened'
      PRESET_FILE=vsx-kernel.preset
      PRESET_NAME=vsx-kernel
      ;;
    7.3.6-vsx-bloat)
      KERNEL_VERSION=7.3.6
      KERNEL_RELEASE=7.3.6-vsx-bloat
      SOURCE_URL=https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.6.tar.xz
      SOURCE_SHA=8183d475a76a0faffa92d6cd500af421f589dfd0300a0f1060bb875e11d45723
      GENERIC_IMAGE=vmlinuz-vsx-bloat
      INITRD_PATH=/boot/initramfs-$KERNEL_RELEASE.img
      BOOTLOADER_ID=vsx-7.3.6-bloat
      ENTRY_TITLE='VSX 7.3.6 Bloat'
      PRESET_FILE=vsx-kernel-bloat.preset
      PRESET_NAME=vsx-kernel-bloat
      ;;
    main)
      KERNEL_VERSION=6.18.65
      KERNEL_RELEASE=6.18.65-vsx
      SOURCE_URL=https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.65.tar.xz
      SOURCE_SHA=
      GENERIC_IMAGE=vmlinuz-vsx-legacy
      INITRD_PATH=/boot/initramfs-$KERNEL_RELEASE.img
      BOOTLOADER_ID=vsx-6.18.65-legacy
      ENTRY_TITLE='VSX 6.18.65 Legacy'
      PRESET_FILE=vsx-kernel.preset
      PRESET_NAME=vsx-kernel
      ;;
    1.0-vsx-joke)
      die '1.0-vsx-joke does not build a bootable kernel'
      ;;
    *)
      die "unknown branch: $BRANCH"
      ;;
  esac
}

prepare_source() {
  local tarball="$BUILD_DIR/linux-$KERNEL_VERSION.tar.xz"
  local branch_marker config_marker config_hash marker_hash fresh=0
  SRC_DIR="$BUILD_DIR/linux-$KERNEL_VERSION"
  branch_marker="$SRC_DIR/.vsx-branch"
  config_marker="$SRC_DIR/.vsx-config-sha256"

  mkdir -p "$BUILD_DIR"

  if [[ ! -f $tarball ]]; then
    printf 'Downloading %s\n' "$SOURCE_URL"
    curl -fL --retry 3 -o "$tarball" "$SOURCE_URL"
  fi

  if [[ -n $SOURCE_SHA ]]; then
    printf '%s  %s\n' "$SOURCE_SHA" "$tarball" | sha256sum -c -
  fi

  if git -C "$REPO_DIR" cat-file -e "$BRANCH:config" 2>/dev/null; then
    config_hash=$(git -C "$REPO_DIR" show "$BRANCH:config" | sha256sum | awk '{print $1}')
  elif (( BRANCH_EXPLICIT )); then
    die "branch config not found: $BRANCH:config"
  else
    config_hash=$(sha256sum "$REPO_DIR/config" | awk '{print $1}')
  fi

  if (( CLEAN )) || [[ ! -f $SRC_DIR/Makefile ]]; then
    fresh=1
  elif [[ -f $branch_marker && $(< "$branch_marker") != "$BRANCH" ]]; then
    fresh=1
  elif [[ ! -f $branch_marker ]]; then
    printf '%s\n' "$BRANCH" > "$branch_marker"
  fi

  if (( fresh )); then
    rm -rf "$SRC_DIR"
    tar -xf "$tarball" -C "$BUILD_DIR"
    printf '%s\n' "$BRANCH" > "$branch_marker"
  else
    printf 'Reusing source tree: %s\n' "$SRC_DIR"
  fi

  marker_hash=""
  [[ -f $config_marker ]] && marker_hash=$(< "$config_marker")

  if (( fresh )) || [[ ! -f $SRC_DIR/.config ]] || [[ $marker_hash != "$config_hash" ]]; then
    if git -C "$REPO_DIR" cat-file -e "$BRANCH:config" 2>/dev/null; then
      git -C "$REPO_DIR" show "$BRANCH:config" > "$SRC_DIR/.config"
    else
      cp "$REPO_DIR/config" "$SRC_DIR/.config"
    fi
    printf '%s\n' "$config_hash" > "$config_marker"
  fi
}

set_make_args() {
  MAKE_ARGS=(
    LLVM=1
    LLVM_IAS=1
    CC=clang
    CXX=clang++
    AR=llvm-ar
    NM=llvm-nm
    LD=ld.lld
    OBJCOPY=llvm-objcopy
    OBJDUMP=llvm-objdump
    STRIP=llvm-strip
    KBUILD_LDFLAGS="--thinlto-jobs=$LTO_JOBS"
    KBUILD_LDFLAGS_MODULE="--thinlto-jobs=$LTO_JOBS"
  )
}

preflight() {
  local free_build free_boot tool

  for tool in make curl tar clang ld.lld llvm-ar llvm-nm llvm-objcopy llvm-objdump llvm-strip bc zstd depmod; do
    command -v "$tool" >/dev/null 2>&1 || die "missing tool: $tool"
  done

  mkdir -p "$BUILD_DIR" /boot
  free_build=$(df -Pm "$BUILD_DIR" | awk 'NR==2 {print $4}')
  free_boot=$(df -Pm /boot | awk 'NR==2 {print $4}')

  [[ $free_build =~ ^[0-9]+$ ]] || die "cannot measure free space in $BUILD_DIR"
  (( free_build >= 6000 )) || die "not enough free space in $BUILD_DIR: ${free_build} MiB, need 6000 MiB"
  [[ $free_boot =~ ^[0-9]+$ ]] || die 'cannot measure free space in /boot'
  (( free_boot >= 300 )) || die "not enough free space in /boot: ${free_boot} MiB, need 300 MiB"
}

verify_kernel_build() {
  local release

  release=$(make -s -C "$SRC_DIR" "${MAKE_ARGS[@]}" kernelrelease)
  [[ $release == "$KERNEL_RELEASE" ]] || die "unexpected kernel release: $release, expected $KERNEL_RELEASE"
  [[ -s $SRC_DIR/arch/x86/boot/bzImage ]] || die 'bzImage missing or empty'
  [[ -s $SRC_DIR/System.map ]] || die 'System.map missing or empty'
  [[ -s $SRC_DIR/.config ]] || die '.config missing or empty'
}

build_kernel() {
  local status

  set_make_args

  printf 'Preparing config with %s jobs\n' "$JOBS"
  make -C "$SRC_DIR" -j"$JOBS" "${MAKE_ARGS[@]}" olddefconfig

  printf 'Building %s with %s jobs\n' "$KERNEL_RELEASE" "$JOBS"
  if make -C "$SRC_DIR" -j"$JOBS" "${MAKE_ARGS[@]}" all; then
    verify_kernel_build
    return 0
  fi
  status=$?

  warn "build failed with status $status; retrying with 1 job and 1 ThinLTO job"
  JOBS=1
  LTO_JOBS=1
  set_make_args

  printf 'Retrying %s with 1 job\n' "$KERNEL_RELEASE"
  make -C "$SRC_DIR" -j1 "${MAKE_ARGS[@]}" all
  verify_kernel_build
}

install_kernel() {
  install -d /boot /lib/modules

  install -Dm644 "$SRC_DIR/arch/x86/boot/bzImage" "/boot/vmlinuz-$KERNEL_RELEASE"
  install -Dm644 "$SRC_DIR/System.map" "/boot/System.map-$KERNEL_RELEASE"
  install -Dm644 "$SRC_DIR/.config" "/boot/config-$KERNEL_RELEASE"
  install -Dm644 "$SRC_DIR/arch/x86/boot/bzImage" "/boot/$GENERIC_IMAGE"

  printf 'Installing modules\n'
  make -C "$SRC_DIR" "${MAKE_ARGS[@]}" INSTALL_MOD_PATH=/ INSTALL_MOD_STRIP=1 modules_install
  depmod -a "$KERNEL_RELEASE"
  rm -f "/lib/modules/$KERNEL_RELEASE/build" "/lib/modules/$KERNEL_RELEASE/source"
  [[ -d /lib/modules/$KERNEL_RELEASE ]] || die "module directory missing: /lib/modules/$KERNEL_RELEASE"
  [[ -s /lib/modules/$KERNEL_RELEASE/modules.dep ]] || die "modules.dep missing or empty for $KERNEL_RELEASE"
}

backup_existing_boot() {
  local stamp dest f count=0
  local -a boot_files=(
    /boot/vmlinuz-*
    /boot/initramfs-*.img
    /boot/System.map-*
    /boot/config-*
    /boot/loader/loader.conf
    /boot/loader/entries/*.conf
    /boot/grub/grub.cfg
    /boot/grub2/grub.cfg
    /boot/efi/EFI/*/grub.cfg
    /etc/default/grub
  )

  if (( NO_BACKUP )); then
    warn 'skipping backup of existing boot files'
    return 0
  fi

  stamp=$(date -u +%Y%m%dT%H%M%SZ)
  dest="$BACKUP_DIR/$stamp"

  for f in "${boot_files[@]}"; do
    [[ -f $f ]] || continue
    if (( count == 0 )); then
      mkdir -p "$dest"
    fi
    case "$f" in
      /boot/*) install -Dm644 "$f" "$dest/boot/${f#/boot/}" ;;
      /etc/*) install -Dm644 "$f" "$dest/etc/${f#/etc/}" ;;
    esac
    count=$((count + 1))
  done

  if (( count == 0 )); then
    warn 'no existing boot files found to back up'
    return 0
  fi

  BACKUP_PATH=$dest
  printf 'Backed up %s existing boot file(s) to %s\n' "$count" "$BACKUP_PATH"
}

generate_initramfs() {
  local preset_tmp="$BUILD_DIR/$PRESET_FILE"
  local preset_image=""

  if (( NO_INITRAMFS )); then
    warn 'skipping initramfs generation'
    return 0
  fi

  if [[ $DISTRO_FAMILY == arch ]] && command -v mkinitcpio >/dev/null 2>&1; then
    if git -C "$REPO_DIR" cat-file -e "$BRANCH:$PRESET_FILE" 2>/dev/null; then
      git -C "$REPO_DIR" show "$BRANCH:$PRESET_FILE" > "$preset_tmp"
    elif [[ -f $REPO_DIR/$PRESET_FILE ]]; then
      cp "$REPO_DIR/$PRESET_FILE" "$preset_tmp"
    fi
    if [[ -f $preset_tmp ]]; then
      while IFS='=' read -r key value; do
        if [[ $key == default_image ]]; then
          preset_image=${value//\'/}
          break
        fi
      done < "$preset_tmp"
      install -Dm644 "$preset_tmp" "/etc/mkinitcpio.d/$PRESET_FILE"
      mkinitcpio -p "$PRESET_NAME"
      if [[ -n $preset_image && -f $preset_image && $preset_image != "$INITRD_PATH" ]]; then
        install -m644 "$preset_image" "$INITRD_PATH"
      fi
      [[ -s $INITRD_PATH ]] || die "initramfs missing or empty: $INITRD_PATH"
      return 0
    fi
  fi

  if command -v dracut >/dev/null 2>&1; then
    dracut --force "$INITRD_PATH" "$KERNEL_RELEASE"
    [[ -s $INITRD_PATH ]] || die "initramfs missing or empty: $INITRD_PATH"
    return 0
  fi

  warn 'no supported initramfs generator found'
}

update_bootloader() {
  local root_uuid root_fstype root_source root_opts cfg tool initrd_line

  if (( NO_BOOTLOADER )); then
    warn 'skipping bootloader update'
    return 0
  fi

  [[ -s /boot/vmlinuz-$KERNEL_RELEASE ]] || die "kernel image missing: /boot/vmlinuz-$KERNEL_RELEASE"

  if [[ -s $INITRD_PATH ]]; then
    initrd_line="initrd /$(basename "$INITRD_PATH")"
  else
    warn "initramfs missing: $INITRD_PATH; bootloader entry will not include one"
    initrd_line=""
  fi

  root_uuid=$(findmnt -no PARTUUID / 2>/dev/null || true)
  root_fstype=$(findmnt -no FSTYPE / 2>/dev/null || true)
  root_source=$(findmnt -no SOURCE / 2>/dev/null || true)

  if [[ -n $root_uuid ]]; then
    root_opts="root=PARTUUID=$root_uuid"
  else
    root_opts="root=${root_source:-UUID=YOUR_ROOT_UUID}"
  fi
  [[ -n $root_fstype ]] && root_opts+=" rootfstype=$root_fstype"
  root_opts+=' rw zswap.enabled=0'

  if [[ -d /boot/loader ]]; then
    install -d /boot/loader/entries
    cat > "/boot/loader/entries/$BOOTLOADER_ID.conf" <<EOF
title $ENTRY_TITLE
version $KERNEL_RELEASE
sort-key $BOOTLOADER_ID
linux /vmlinuz-$KERNEL_RELEASE
$initrd_line
options $root_opts
EOF
    if [[ -f /boot/loader/loader.conf ]] && grep -q '^default[[:space:]]' /boot/loader/loader.conf; then
      sed -i "s/^default[[:space:]].*/default $BOOTLOADER_ID/" /boot/loader/loader.conf
    elif [[ -f /boot/loader/loader.conf ]]; then
      printf 'default %s\n' "$BOOTLOADER_ID" >> /boot/loader/loader.conf
    else
      printf 'default %s\ntimeout 10\n' "$BOOTLOADER_ID" > /boot/loader/loader.conf
    fi
    printf 'Wrote systemd-boot entry: %s\n' "/boot/loader/entries/$BOOTLOADER_ID.conf"
  fi

  if command -v update-grub >/dev/null 2>&1; then
    update-grub || true
    return 0
  fi

  for tool in grub-mkconfig grub2-mkconfig; do
    if command -v "$tool" >/dev/null 2>&1; then
      for cfg in /boot/grub/grub.cfg /boot/grub2/grub.cfg /boot/efi/EFI/fedora/grub.cfg /boot/efi/EFI/redhat/grub.cfg /boot/efi/EFI/centos/grub.cfg; do
        if [[ -d $(dirname "$cfg") ]]; then
          "$tool" -o "$cfg" || true
        fi
      done
    fi
  done
}

while (($#)); do
  case "$1" in
    --branch)
      BRANCH=${2:?--branch needs a value}
      BRANCH_EXPLICIT=1
      shift 2
      ;;
    --repo)
      REPO_DIR=${2:?--repo needs a value}
      shift 2
      ;;
    --build-dir)
      BUILD_DIR=${2:?--build-dir needs a value}
      shift 2
      ;;
    --clean)
      CLEAN=1
      shift
      ;;
    --jobs)
      JOBS=${2:?--jobs needs a value}
      shift 2
      ;;
    --lto-jobs)
      LTO_JOBS=${2:?--lto-jobs needs a value}
      shift 2
      ;;
    --yes)
      YES=1
      shift
      ;;
    --ask)
      YES=0
      shift
      ;;
    --no-initramfs)
      NO_INITRAMFS=1
      shift
      ;;
    --bt-install)
      NO_BOOTLOADER=0
      shift
      ;;
    --bootloader-only)
      BOOTLOADER_ONLY=1
      NO_BOOTLOADER=0
      shift
      ;;
    --no-bootloader)
      NO_BOOTLOADER=1
      shift
      ;;
    --no-backup)
      NO_BACKUP=1
      shift
      ;;
    --backup-dir)
      BACKUP_DIR=${2:?--backup-dir needs a value}
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "unknown option: $1"
      ;;
  esac
done

if (( EUID != 0 )); then
  exec sudo -E "$0" "${ARGS[@]}"
fi

REPO_DIR=$(cd -- "$REPO_DIR" && pwd)
[[ -f $REPO_DIR/config ]] || die "no config found in $REPO_DIR"

BRANCH=$(resolve_branch)
BRANCH=${BRANCH#refs/heads/}
BRANCH=${BRANCH#origin/}
set_profile

if (( BOOTLOADER_ONLY )); then
  NO_BOOTLOADER=0
  backup_existing_boot
  update_bootloader
  printf '\nBootloader updated for %s\n' "$KERNEL_RELEASE"
  exit 0
fi

choose_default_jobs
JOBS=${JOBS:-$AUTO_JOBS}
LTO_JOBS=${LTO_JOBS:-$AUTO_LTO_JOBS}
(( LTO_JOBS > JOBS )) && LTO_JOBS=$JOBS

[[ $JOBS =~ ^[0-9]+$ ]] || die '--jobs must be a number'
[[ $LTO_JOBS =~ ^[0-9]+$ ]] || die '--lto-jobs must be a number'
(( JOBS > 0 )) || die '--jobs must be greater than zero'
(( LTO_JOBS > 0 )) || die '--lto-jobs must be greater than zero'

detect_distro
set_installer

printf 'Distro: %s\n' "$DISTRO_PRETTY"
printf 'Distro ID: %s\n' "$DISTRO_ID"
printf 'Family: %s\n' "$DISTRO_FAMILY"
printf 'Installer: %s\n' "$INSTALLER"
printf 'Branch: %s\n' "$BRANCH"
printf 'Kernel: %s\n' "$KERNEL_RELEASE"
printf 'Available RAM: %s MiB\n' "$AVAILABLE_MIB"
printf 'Jobs: %s\n' "$JOBS"
printf 'ThinLTO jobs: %s\n' "$LTO_JOBS"

confirm 'Continue?' || die 'aborted'

install_dependencies
preflight
prepare_source
build_kernel
backup_existing_boot
install_kernel
generate_initramfs
update_bootloader

printf '\nInstalled %s\n' "$KERNEL_RELEASE"
if (( NO_BOOTLOADER )); then
  printf 'Bootloader was not modified. Run with --bt-install or make bt-install to add it.\n'
else
  printf 'Reboot and select %s.\n' "$ENTRY_TITLE"
fi
printf 'Verify with: uname -r\n'
