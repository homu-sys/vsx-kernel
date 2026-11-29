# Welcome to the VSX kernel source tree — `1.0-vsx-joke`

This branch is a joke/novelty package for Linux `1.0`. It does not build or install a bootable kernel.

It installs the real Linux 1.0 source tarball and a release file under:

`/usr/share/vsx-kernel-1.0-joke/`

This is for funs and jokes only. Do not try to boot it.

## What you will find here

- Linux 1.0 source tarball
- a release file saying `1.0-vsx-joke`
- no `/boot` changes
- no kernel modules
- no bootloader entry
- absolutely no serious daily-use value

## Branches

- `7.3.6-stable` — stable 7.3.6 VSX kernel
- `hardened-vsx` — hardened 7.3.6 VSX kernel
- `7.3.6-vsx-bloat` — joke branch with everything enabled
- `1.0-vsx-joke` — novelty Linux 1.0 package
- `main` — legacy 6.18.65 branch

## Installation on Arch Linux

```sh
git clone -b 1.0-vsx-joke --single-branch https://github.com/homu-sys/vsx-kernel.git ~/vsx-kernel-1.0-joke; cd ~/vsx-kernel-1.0-joke; makepkg -si
```

Package name:

- `vsx-kernel-1.0-joke`

### Update (in case there is a new joke update)

```sh
cd ~/vsx-kernel-1.0-joke
git pull --ff-only
rm -f ./*.pkg.tar.zst
makepkg -si
```

## Non-Arch Linux systems

There is no `makepkg` and no real kernel build here. If you only want the historical source, download it manually:

```sh
mkdir -p ~/linux-1.0-vsx-joke
cd ~/linux-1.0-vsx-joke
curl -fLO https://cdn.kernel.org/pub/linux/kernel/v1.0/linux-1.0.tar.xz
tar -xf linux-1.0.tar.xz
```

Do not copy it to `/boot` and do not reboot into it.

## Bootloader

Not applicable. This branch does not install a kernel image, initramfs, modules, or bootloader entry.

### Verifying (optional)

On Arch:

```sh
pacman -Q vsx-kernel-1.0-joke
ls -la /usr/share/vsx-kernel-1.0-joke/
```

You should see `linux-1.0.tar.xz` and `release`.

`uname -r` will not change.

## Wide installer

`install-vsx-kernel.sh` detects over 20 distro IDs from `/etc/os-release` and uses the right package manager to install build dependencies, then builds and installs the selected branch.
This branch is not bootable; use a buildable branch with the installer.


```sh
./install-vsx-kernel.sh --branch 7.3.6-stable
```

Recognized families include Arch or Visnux/pacman, Debian/apt, Fedora or RHEL/dnf, SUSE/zypper, Alpine/apk, Void/xbps, Gentoo/emerge, Solus/eopkg, Slackware/slackpkg, and CRUX/prt-get.

### Build killed with Error 137

Error 137 means the build was killed, usually by the OOM killer during the ThinLTO `vmlinux.o` link. Rerun with one job.
This branch is not bootable; use a buildable branch with the installer.


```sh
./install-vsx-kernel.sh --branch 7.3.6-stable --jobs 1 --lto-jobs 1
```

The installer now auto-picks lower job counts on low-RAM systems and inside memory-limited containers.

## Suggestions

If you have any suggestions, open an issue!
