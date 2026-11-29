# Welcome to the VSX kernel source tree — `hardened-vsx`

This branch contains the hardened VSX kernel for Linux `7.3.6`. It is based on `7.3.6-stable` with extra security hardening options enabled.

Kernel release: `7.3.6-vsx-hardened`.

Do not install kernels unless you can boot a previous kernel from your bootloader.

## What you will find here

- hardened 7.3.6 VSX kernel
- LLVM/Clang and ThinLTO build
- broad desktop hardware support
- hardening options such as Yama, Landlock, hardened usercopy, FORTIFY_SOURCE, strong stack protector, strict RWX, KASLR, and slab freelist hardening

This branch uses the same package names as `7.3.6-stable`, so do not expect to install both at the same time.

## Branches

- `7.3.6-stable` — stable 7.3.6 VSX kernel
- `hardened-vsx` — hardened 7.3.6 VSX kernel
- `7.3.6-vsx-bloat` — joke branch with everything enabled
- `1.0-vsx-joke` — novelty Linux 1.0 package
- `main` — legacy 6.18.65 branch

## Installation on Arch Linux

```sh
git clone -b hardened-vsx --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel-hardened; cd ~/vsx-kernel-hardened; makepkg -si
```

### Update (in case there is a new kernel update)

```sh
cd ~/vsx-kernel-hardened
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
git clone -b hardened-vsx --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel-hardened
cd ~/vsx-kernel-hardened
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
sudo install -Dm644 arch/x86/boot/bzImage /boot/vmlinuz-7.3.6-vsx-hardened
sudo install -Dm644 System.map /boot/System.map-7.3.6-vsx-hardened
sudo install -Dm644 ../config /boot/config-7.3.6-vsx-hardened
sudo make modules_install INSTALL_MOD_PATH=/ INSTALL_MOD_STRIP=1
sudo depmod 7.3.6-vsx-hardened
```

Generate an initramfs:

```sh
sudo dracut --kver 7.3.6-vsx-hardened /boot/initramfs-vsx.img
```

Then update your bootloader config using your distro's normal command.

## Bootloader

For systemd-boot, add `/boot/loader/entries/vsx-hardened.conf`:

```conf
title VSX 7.3.6 Hardened
linux /vmlinuz-7.3.6-vsx-hardened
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
sudo bootctl list
```

On systemd-boot, reboot and select `VSX 7.3.6 Hardened`.

### Verifying (optional)

```sh
uname -r
```

If it prints `7.3.6-vsx-hardened`, you are done!

## Wide installer

`install-vsx-kernel.sh` detects over 20 distro IDs from `/etc/os-release` and uses the right package manager to install build dependencies, then builds and installs the selected branch.

```sh
./install-vsx-kernel.sh --branch hardened-vsx
```

Recognized families include Arch or Visnux/pacman, Debian/apt, Fedora or RHEL/dnf, SUSE/zypper, Alpine/apk, Void/xbps, Gentoo/emerge, Solus/eopkg, Slackware/slackpkg, and CRUX/prt-get.

### Build killed with Error 137

Error 137 means the build was killed, usually by the OOM killer during the ThinLTO `vmlinux.o` link. Rerun with one job.

```sh
./install-vsx-kernel.sh --branch hardened-vsx --jobs 1 --lto-jobs 1
```

The installer now auto-picks lower job counts on low-RAM systems and inside memory-limited containers.

## Notes

- Keep a known-good kernel entry in your bootloader.
- Module signature forcing is not enabled, so out-of-tree modules can still load.
- Build defaults to all CPU cores. For low RAM, use `VSX_JOBS=1 makepkg -si`.

## Suggestions

If you have any suggestions, open an issue!
