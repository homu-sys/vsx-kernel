pkgbase=vsx-kernel-1.0-joke
pkgname=('vsx-kernel-1.0-joke')
pkgver=1.0
pkgrel=1
pkgdesc='Novelty VSX Linux 1.0 kernel package; do not boot this'
arch=('any')
url='https://github.com/homu-sys/vsx-kernel'
license=('GPL-2.0-only')
source=("https://cdn.kernel.org/pub/linux/kernel/v1.0/linux-${pkgver}.tar.xz")
sha256sums=('a1bc598111df3002271c367adddab978c42549db9f17e698dc7f65d4304ff5ed')

package() {
  install -Dm644 "$srcdir/linux-$pkgver.tar.xz" "$pkgdir/usr/share/$pkgbase/linux-$pkgver.tar.xz"
  printf '1.0-vsx-joke\n' | install -Dm644 /dev/stdin "$pkgdir/usr/share/$pkgbase/release"
}
