# Welcome to the VSX kernel source tree — `7.3.6-stable`

This branch contains the daily-use VSX kernel for Linux `7.3.6`. It is built with LLVM/Clang, ThinLTO, `-Os`, and a broad desktop hardware config.

Do not install kernels unless you can boot a previous kernel from your bootloader.

## What you will find here

- 7.x kernels
- 6.18.x kernels
- a very, very, very bloated kernel
- a 1.0 kernel

And much more!

## Branches

- `7.3.6-stable` — stable 7.3.6 VSX kernel
- `hardened-vsx` — hardened 7.3.6 VSX kernel
- `7.3.6-vsx-bloat` — joke branch with everything enabled
- `1.0-vsx-joke` — novelty Linux 1.0 package
- `main` — legacy 6.18.65 branch

## Installation on Arch Linux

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

Generate an initramfs:

```sh
sudo dracut --force /boot/initramfs-7.3.6-vsx.img 7.3.6-vsx
```

Then run `make bt-install` or update your bootloader config using your distro's normal command.

## Bootloader

For systemd-boot, add `/boot/loader/entries/vsx-7.3.6.conf`:

```conf
title VSX 7.3.6
version 7.3.6-vsx
sort-key vsx-7.3.6
linux /vmlinuz-7.3.6-vsx
initrd /initramfs-7.3.6-vsx.img
options root=PARTUUID=YOUR_ROOT_PARTUUID rw rootfstype=YOUR_ROOT_FSTYPE
```

Run `./install-vsx-kernel.sh --bt-install` or `make bt-install` to write this entry and set `vsx-7.3.6` as the systemd-boot default. Bootloader updates are opt-in so a build-only install never changes your boot menu. Other kernel entries stay in place as bootable fallbacks.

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

## Wide installer

`install-vsx-kernel.sh` detects over 20 distro IDs from `/etc/os-release` and uses the right package manager to install build dependencies, then builds and installs the selected branch.

```sh
./install-vsx-kernel.sh --branch 7.3.6-stable
```

The installer is non-interactive by default. It builds, backs up the existing boot files, and installs the kernel. Bootloader changes are opt-in with `--bt-install`. Use `--ask` if you want the old confirmation prompt.

Useful options:

```sh
./install-vsx-kernel.sh --branch 7.3.6-stable
./install-vsx-kernel.sh --branch 7.3.6-stable --bt-install
./install-vsx-kernel.sh --branch hardened-vsx --jobs 4 --lto-jobs 2 --bt-install
./install-vsx-kernel.sh --branch 7.3.6-stable --ask
./install-vsx-kernel.sh --branch 7.3.6-vsx-bloat --no-initramfs --no-bootloader
./install-vsx-kernel.sh --branch 7.3.6-stable --no-backup
./install-vsx-kernel.sh --branch 7.3.6-stable --clean
./install-vsx-kernel.sh --help
```

To update only the bootloader after the kernel is already installed:

```sh
./install-vsx-kernel.sh --bt-install --bootloader-only
make bt-install
```

Existing kernels and bootloader files are copied to `/var/backups/vsx-kernel/<UTC timestamp>/` before installation. Old kernel entries are left in the boot menu, so they remain available as fallbacks. Use `--backup-dir PATH` to store backups elsewhere, or `--no-backup` to skip the copy.

Recognized families include Arch or Visnux/pacman, Debian/apt, Fedora or RHEL/dnf, SUSE/zypper, Alpine/apk, Void/xbps, Gentoo/emerge, Solus/eopkg, Slackware/slackpkg, and CRUX/prt-get.

The installer reuses `/tmp/vsx-kernel-build` by default so interrupted builds continue from cached objects. Use `--clean` to force a fresh source tree.

### Build killed with Error 137

Error 137 means the build was killed, usually by the OOM killer during the ThinLTO `vmlinux.o` link. Rerun with one job:

```sh
./install-vsx-kernel.sh --branch 7.3.6-stable --jobs 1 --lto-jobs 1
```

The installer now auto-picks lower job counts on low-RAM systems and inside memory-limited containers. If a build still fails, it retries once at one build job and one ThinLTO job without wiping cached objects.

### Built-in failsafes

The installer checks required tools and free space, backs up existing boot files, verifies the generated kernel release before installing, verifies modules and initramfs after generation, and detects changed branch configs when reusing `/tmp/vsx-kernel-build`.

### Lightweight hardening

`7.3.6-stable` enables low-cost hardening: slab freelist randomization and hardening, page shuffling, kernel stack offset randomization by default, dmesg restriction, Yama, Landlock, kernel lockdown, fortified userspace copies, hardened usercopy, W+X boot checks, stack-end checks, strict device-memory access, and disables `/dev/port` and `/proc/kcore`. Debug-heavy options stay off to keep the kernel small and fast.

## Notes

- Keep a known-good kernel entry in your bootloader.
- Build defaults to all CPU cores. For low RAM, use `VSX_JOBS=1 makepkg -si`.
- The bloated and 1.0 kernels are for fun, not daily use.

## Suggestions

If you have any suggestions, open an issue!
