pkgbase=vsx-kernel-bloat
pkgname=('vsx-kernel-bloat' 'vsx-kernel-bloat-headers')
pkgver=7.3.6
pkgrel=1
pkgdesc='Absurdly bloated VSX Linux kernel for fun, not daily use'
arch=('x86_64')
makedepends=('bc' 'bison' 'clang' 'flex' 'libelf' 'lld' 'llvm' 'openssl' 'pahole')
url='https://github.com/homu-sys/vsx-kernel'
license=('GPL-2.0-only')
options=('!strip')
_srcname=linux-$pkgver
_llvm_prefix=${LLVM_PREFIX:-}
_jobs=${VSX_JOBS:-$(nproc)}
_lto_jobs=${VSX_LTO_JOBS:-$(nproc)}
_make() {
  make -s -j"$_jobs" LLVM=1 LLVM_IAS=1 \
    CC="${_llvm_prefix}clang" CXX="${_llvm_prefix}clang++" \
    AR="${_llvm_prefix}llvm-ar" NM="${_llvm_prefix}llvm-nm" \
    LD="${_llvm_prefix}ld.lld" OBJCOPY="${_llvm_prefix}llvm-objcopy" \
    OBJDUMP="${_llvm_prefix}llvm-objdump" STRIP="${_llvm_prefix}llvm-strip" \
    KBUILD_LDFLAGS="--thinlto-jobs=$_lto_jobs" KBUILD_LDFLAGS_MODULE="--thinlto-jobs=$_lto_jobs" \
    "$@"
}
source=(
  "https://cdn.kernel.org/pub/linux/kernel/v7.x/${_srcname}.tar.xz"
  config
  vsx-kernel-bloat.preset
)
sha256sums=(
  '8183d475a76a0faffa92d6cd500af421f589dfd0300a0f1060bb875e11d45723'
  'SKIP'
  'SKIP'
)

prepare() {
  cd "$_srcname"
  cp ../config .config
  _make olddefconfig
}

build() {
  cd "$_srcname"
  _make all
}

_package-headers() {
  cd "$_srcname"
  _make modules_prepare
  local _kernver="$(_make kernelrelease)"

  local builddir="$pkgdir/usr/lib/modules/$_kernver/build"

  install -d "$builddir"
  cp -a Makefile Module.symvers System.map .config include scripts "$builddir/"
  install -Dm644 arch/x86/Makefile "$builddir/arch/x86/Makefile"
  install -Dm644 arch/x86/Kbuild "$builddir/arch/x86/Kbuild"
  cp -a arch/x86/include "$builddir/arch/x86/include"
}

package_vsx-kernel-bloat() {
  cd "$_srcname"
  local _kernver="$(_make kernelrelease)"

  depends=('coreutils' 'kmod' 'initramfs' 'linux-firmware')
  optdepends=(
    'crda: to set the correct wireless channels of your country'
    'linux-firmware-marvell: firmware for Marvell devices'
    'nvidia-open: NVIDIA open kernel modules'
  )
  backup=('etc/mkinitcpio.d/vsx-kernel-bloat.preset')

  install -Dm644 ../config "$pkgdir/boot/config-$_kernver"
  install -Dm644 System.map "$pkgdir/boot/System.map-$_kernver"
  install -Dm644 vmlinux "$pkgdir/boot/vmlinux-$_kernver"
  install -Dm644 arch/x86/boot/bzImage "$pkgdir/boot/vmlinuz-$_kernver"
  install -Dm644 arch/x86/boot/bzImage "$pkgdir/boot/vmlinuz-vsx-bloat"

  install -d "$pkgdir/usr/lib/modules/$_kernver"
  _make modules_install INSTALL_MOD_PATH="$pkgdir/usr"
  depmod -b "$pkgdir/usr" "$_kernver"

  install -Dm644 ../vsx-kernel-bloat.preset "$pkgdir/etc/mkinitcpio.d/vsx-kernel-bloat.preset"
}

package_vsx-kernel-bloat-headers() {
  pkgdesc='Header files and scripts for building modules for vsx-kernel-bloat'
  depends=('coreutils')

  _package-headers
}
