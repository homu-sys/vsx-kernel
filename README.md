# Welcome to the VSX kernel source tree — `main` legacy 6.18.65

This is the legacy `main` branch. It contains the original VSX kernel based on Linux `6.18.65`.

Kernel release: `6.18.65-vsx`.

For new installs, prefer `7.3.6-stable`. This branch is kept for history, low-memory builds, and older Visnux setups.

Do not install kernels unless you can boot a previous kernel from your bootloader.

## What you will find here

- Linux 6.18.65 source
- LLVM/Clang and ThinLTO build
- low-memory build defaults
- a slim VSX desktop/rescue config
- older VSX package behavior

## Branches

- `7.3.6-stable` — stable 7.3.6 VSX kernel
- `hardened-vsx` — hardened 7.3.6 VSX kernel
- `7.3.6-vsx-bloat` — joke branch with everything enabled
- `1.0-vsx-joke` — novelty Linux 1.0 package
- `main` — legacy 6.18.65 branch

## Installation on Arch Linux

```sh
git clone -b main --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel-legacy; cd ~/vsx-kernel-legacy; makepkg -si
```

If this legacy branch complains about missing `bc`, install it first:

```sh
sudo pacman -S --needed bc
```

### Update (in case there is a new kernel update)

```sh
cd ~/vsx-kernel-legacy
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
git clone -b main --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel-legacy
cd ~/vsx-kernel-legacy
curl -fLO https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.65.tar.xz
tar -xf linux-6.18.65.tar.xz
cd linux-6.18.65
cp ../config .config
```

This branch is designed for low-RAM builds, so use one job:

```sh
make -j1 LLVM=1 LLVM_IAS=1 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump KBUILD_LDFLAGS=--thinlto-jobs=1 KBUILD_LDFLAGS_MODULE=--thinlto-jobs=1 olddefconfig
make -j1 LLVM=1 LLVM_IAS=1 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump KBUILD_LDFLAGS=--thinlto-jobs=1 KBUILD_LDFLAGS_MODULE=--thinlto-jobs=1
```

Install the kernel and modules:

```sh
sudo install -Dm644 arch/x86/boot/bzImage /boot/vmlinuz-6.18.65-vsx
sudo install -Dm644 System.map /boot/System.map-6.18.65-vsx
sudo install -Dm644 ../config /boot/config-6.18.65-vsx
sudo make modules_install INSTALL_MOD_PATH=/ INSTALL_MOD_STRIP=1 KBUILD_LDFLAGS=--thinlto-jobs=1 KBUILD_LDFLAGS_MODULE=--thinlto-jobs=1
sudo depmod 6.18.65-vsx
```

Generate an initramfs:

```sh
sudo dracut --kver 6.18.65-vsx /boot/initramfs-vsx.img
```

Then update your bootloader config using your distro's normal command.

## Bootloader

For systemd-boot, add `/boot/loader/entries/vsx-legacy.conf`:

```conf
title VSX 6.18.65 Legacy
linux /vmlinuz-6.18.65-vsx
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

On systemd-boot, reboot and select `VSX 6.18.65 Legacy`.

### Verifying (optional)

```sh
uname -r
```

If it prints `6.18.65-vsx`, you are done!

## Wide installer

`install-vsx-kernel.sh` detects over 20 distro IDs from `/etc/os-release` and uses the right package manager to install build dependencies, then builds and installs the selected branch.

```sh
./install-vsx-kernel.sh --branch main
```

Recognized families include Arch or Visnux/pacman, Debian/apt, Fedora or RHEL/dnf, SUSE/zypper, Alpine/apk, Void/xbps, Gentoo/emerge, Solus/eopkg, Slackware/slackpkg, and CRUX/prt-get.

### Build killed with Error 137

Error 137 means the build was killed, usually by the OOM killer during the ThinLTO `vmlinux.o` link. Rerun with one job.

```sh
./install-vsx-kernel.sh --branch main --jobs 1 --lto-jobs 1
```

The installer now auto-picks lower job counts on low-RAM systems and inside memory-limited containers.

## Notes

- Keep a known-good kernel entry in your bootloader.
- This branch builds slowly on purpose because it defaults to one job.
- For new installs, use `7.3.6-stable`.

## Suggestions

If you have any suggestions, open an issue!
