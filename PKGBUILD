pkgbase=vsx-kernel
pkgname=('vsx-kernel' 'vsx-kernel-headers')
pkgver=6.18.65
pkgrel=1
pkgdesc='VSX Linux kernel, optimized for a small but complete desktop and rescue system'
arch=('x86_64')
url='https://github.com/homu-sys/vsx-kernel'
license=('GPL-2.0-only')
options=('!strip')
_srcname=linux-$pkgver
source=(
  "https://cdn.kernel.org/pub/linux/kernel/v6.x/${_srcname}.tar.xz"
  config
  vsx-kernel.preset
)
sha256sums=(
  'c92606f956f09dc50b5a0e2af9e86763fce27ada1647de97f8d1ac8cfc95801d'
  'SKIP'
  'SKIP'
)

prepare() {
  cd "$_srcname"
  cp ../config .config
  make -s olddefconfig
}

build() {
  cd "$_srcname"
  make -s -j$(nproc) all
}

_package-headers() {
  cd "$_srcname"
  make -s modules_prepare
  local _kernver="$(make -s kernelrelease)"

  local builddir="$pkgdir/usr/lib/modules/$_kernver/build"

  install -d "$builddir"
  cp -a Makefile Module.symvers System.map .config include scripts "$builddir/"
  install -Dm644 arch/x86/Makefile "$builddir/arch/x86/Makefile"
  install -Dm644 arch/x86/Kbuild "$builddir/arch/x86/Kbuild"
  cp -a arch/x86/include "$builddir/arch/x86/include"
}

package_vsx-kernel() {
  cd "$_srcname"
  local _kernver="$(make -s kernelrelease)"

  depends=('coreutils' 'kmod' 'initramfs' 'linux-firmware')
  optdepends=(
    'crda: to set the correct wireless channels of your country'
    'linux-firmware-marvell: firmware for Marvell devices'
    'nvidia-open: NVIDIA open kernel modules'
  )
  backup=('etc/mkinitcpio.d/vsx-kernel.preset')

  install -Dm644 ../config "$pkgdir/boot/config-$_kernver"
  install -Dm644 System.map "$pkgdir/boot/System.map-$_kernver"
  install -Dm644 arch/x86/boot/bzImage "$pkgdir/boot/vmlinuz-$_kernver"
  ln -s "vmlinuz-$_kernver" "$pkgdir/boot/vmlinuz-vsx"

  install -d "$pkgdir/usr/lib/modules/$_kernver"
  make -s modules_install INSTALL_MOD_PATH="$pkgdir" INSTALL_MOD_STRIP=1
  rm -f "$pkgdir/usr/lib/modules/$_kernver/build" "$pkgdir/usr/lib/modules/$_kernver/source"
  depmod -b "$pkgdir/usr" "$_kernver"

  install -Dm644 ../vsx-kernel.preset "$pkgdir/etc/mkinitcpio.d/vsx-kernel.preset"
}

package_vsx-kernel-headers() {
  pkgdesc='Header files and scripts for building modules for vsx-kernel'
  depends=('coreutils')

  _package-headers
}
