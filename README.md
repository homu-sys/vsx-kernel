# Welcome to the VSX kernel source tree!

## What you will find here

- 7.x kernels
- 6.18.x kernels
- a very, very, very bloated kernel
- a 1.0 kernel

And much more!

## Installation

A basic clone and install on Arch Linux is simple:

```sh
git clone -b 7.3.6-stable --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel; cd ~/vsx-kernel; makepkg -si
```

### Update (in case there is a new kernel update)

```sh
cd ~/vsx-kernel
git pull --ff-only
rm -f ./*.pkg.tar.zst
makepkg -si
```

## Non-Arch Linux systems

`makepkg` and `PKGBUILD` are Arch-specific. On other distros, build the kernel manually.

Install build dependencies first. Examples:

Debian/Ubuntu:

```sh
sudo apt install build-essential clang lld llvm bc flex bison libelf-dev libssl-dev pahole zstd xz-utils curl
```

Fedora:

```sh
sudo dnf install clang lld llvm bc flex bison elfutils-libelf-devel openssl-devel pahole zstd xz curl
```

Then clone and build:

```sh
git clone -b 7.3.6-stable --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel
cd ~/vsx-kernel
curl -fLO https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.6.tar.xz
tar -xf linux-7.3.6.tar.xz
cd linux-7.3.6
cp ../config .config
```

```sh
make LLVM=1 LLVM_IAS=1 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump olddefconfig
make -j"$(nproc)" LLVM=1 LLVM_IAS=1 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump
```

Install the kernel and modules:

```sh
sudo install -Dm644 arch/x86/boot/bzImage /boot/vmlinuz-7.3.6-vsx
sudo install -Dm644 System.map /boot/System.map-7.3.6-vsx
sudo install -Dm644 ../config /boot/config-7.3.6-vsx
sudo make modules_install INSTALL_MOD_PATH=/ INSTALL_MOD_STRIP=1
sudo depmod 7.3.6-vsx
```

Generate an initramfs with your distro's tool, for example:

```sh
sudo dracut --kver 7.3.6-vsx /boot/initramfs-7.3.6-vsx.img
```

or, if using systemd-boot with the filename from this README:

```sh
sudo dracut --kver 7.3.6-vsx /boot/initramfs-vsx.img
```

Then update your bootloader config using your distro's normal command.

## Bootloader

For systemd-boot, add `/boot/loader/entries/vsx.conf`:

```conf
title VSX 7.3.6
linux /vmlinuz-7.3.6-vsx
initrd /initramfs-vsx.img
options root=PARTUUID=YOUR_ROOT_PARTUUID rw rootfstype=YOUR_ROOT_FSTYPE
```

Find the correct values with:

```sh
findmnt -no PARTUUID /
findmnt -no FSTYPE /
```

Then run:

```sh
sudo mkinitcpio -p vsx-kernel
sudo bootctl list
```

On systemd-boot, reboot and select `VSX 7.3.6`.

### Verifying (optional)

```sh
uname -r
```

If it prints `7.3.6-vsx`, you are done!

## Notes

- Keep a known-good kernel entry in your bootloader.
- Build defaults to all CPU cores. For low RAM, use `VSX_JOBS=1 makepkg -si` on Arch.
- The bloated and 1.0 kernels are for fun, not daily use.

## Suggestions

If you have any suggestions, open an issue!
