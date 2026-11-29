# Welcome to the VSX kernel source tree — `7.3.6-vsx-bloat`

This is the joke/bloat branch. It uses `allyesconfig` for Linux `7.3.6`, so almost everything is enabled as built-in.

Kernel release: `7.3.6-vsx-bloat`.

This branch is for fun and experiments only. Do not daily drive it.

## What you will find here

- `allyesconfig` with over 15,000 built-in options
- debug info
- KASAN
- UBSAN
- ftrace and tracing
- many drivers, filesystems, protocols, and subsystems
- unstripped `vmlinux`

The built kernel and package can be extremely large. The build can take a very long time and may fail because some options do not play nicely together.

## Branches

- `7.3.6-stable` — stable 7.3.6 VSX kernel
- `hardened-vsx` — hardened 7.3.6 VSX kernel
- `7.3.6-vsx-bloat` — joke branch with everything enabled
- `1.0-vsx-joke` — novelty Linux 1.0 package
- `main` — legacy 6.18.65 branch

## Installation on Arch Linux

```sh
git clone -b 7.3.6-vsx-bloat --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel-bloat; cd ~/vsx-kernel-bloat; makepkg -si
```

The package names are:

- `vsx-kernel-bloat`
- `vsx-kernel-bloat-headers`

### Update (in case there is a new kernel update)

```sh
cd ~/vsx-kernel-bloat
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
git clone -b 7.3.6-vsx-bloat --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel-bloat
cd ~/vsx-kernel-bloat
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
sudo install -Dm644 arch/x86/boot/bzImage /boot/vmlinuz-7.3.6-vsx-bloat
sudo install -Dm644 vmlinux /boot/vmlinux-7.3.6-vsx-bloat
sudo install -Dm644 System.map /boot/System.map-7.3.6-vsx-bloat
sudo install -Dm644 ../config /boot/config-7.3.6-vsx-bloat
sudo make modules_install INSTALL_MOD_PATH=/
sudo depmod 7.3.6-vsx-bloat
```

Generate an initramfs:

```sh
sudo dracut --kver 7.3.6-vsx-bloat /boot/initramfs-vsx-bloat.img
```

Then update your bootloader config using your distro's normal command.

## Bootloader

For systemd-boot, add `/boot/loader/entries/vsx-bloat.conf`:

```conf
title VSX 7.3.6 Bloat
linux /vmlinuz-7.3.6-vsx-bloat
initrd /initramfs-vsx-bloat.img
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

On systemd-boot, reboot and select `VSX 7.3.6 Bloat` only if you are feeling brave.

### Verifying (optional)

```sh
uname -r
```

If it prints `7.3.6-vsx-bloat`, you are done!

## Wide installer

`install-vsx-kernel.sh` detects over 20 distro IDs from `/etc/os-release` and uses the right package manager to install build dependencies, then builds and installs the selected branch.

```sh
./install-vsx-kernel.sh --branch 7.3.6-vsx-bloat
```

Recognized families include Arch or Visnux/pacman, Debian/apt, Fedora or RHEL/dnf, SUSE/zypper, Alpine/apk, Void/xbps, Gentoo/emerge, Solus/eopkg, Slackware/slackpkg, and CRUX/prt-get.

### Build killed with Error 137

Error 137 means the build was killed, usually by the OOM killer during the ThinLTO `vmlinux.o` link. Rerun with one job.

```sh
./install-vsx-kernel.sh --branch 7.3.6-vsx-bloat --jobs 1 --lto-jobs 1
```

The installer now auto-picks lower job counts on low-RAM systems and inside memory-limited containers.

## Notes

- Keep a known-good kernel entry in your bootloader.
- This branch is intentionally enormous.
- This branch may fail to build or boot.
- Do not use this as your only kernel.

## Suggestions

If you have any suggestions, open an issue!
