# Kali NetHunter on Samsung Galaxy A51 (SM-A515F)

This document records the reproducible baseline-kernel build and
NetHunter packaging workflow for the Samsung Galaxy A51 (`a51`,
Exynos9611).

> **Status / important distinction**
>
> -   The baseline ARM64 kernel build described below was successfully
>     completed in WSL Ubuntu.
> -   The NetHunter installer registration and package build commands
>     are the intended next steps, but the resulting ZIP has **not yet
>     been confirmed to install and boot on the phone**.
> -   Therefore, this is a reproducible build record, not a claim that a
>     fully tested, final NetHunter kernel/installer has been validated.
> -   This baseline does **not** add NetHunter-specific kernel features
>     such as USB HID, monitor mode, or wireless injection. It packages
>     the existing baseline kernel with the Kali NetHunter userspace.

Do not describe a package as working until it has been flashed and
boot-tested on the device.

------------------------------------------------------------------------

## 0. Prepare the Samsung Galaxy A51

Before building or flashing anything, make sure you have the correct SM-A515F model.
Do not use firmware, recovery, or boot images from a different Samsung model or
variant.

### Unlock the bootloader

Unlocking removes the bootloader lock and may erase all data on the phone.
Back up personal data first.

Use this XDA or official bootloader-unlock [guide](https://xdaforums.com/t/how-to-unlock-bootloader-galaxy-a51.4212359/)

Typical preparation steps:

1. On the phone, open **Settings > About phone > Software information**.
2. Tap **Build number** seven times to enable developer options.
3. Open **Settings > Developer options** and enable **OEM unlocking**.
4. Power off the phone and enter Download mode.
5. Hold **Volume Up** and accept the unlock warning to confirm bootloader unlock.
6. Wait for the phone to wipe and complete setup.

### Download the required files

Download files only for **SM-A515F** and keep stock firmware available for recovery:

- Stock or recent firmware: [URL](https://samfw.com/firmware/SM-A515F)
- Official TWRP recovery: [URL](https://twrp.me/samsung/samsunggalaxya51.html)
- PixelOS Android 16 ROM: [URL](https://xdaforums.com/t/pixelos-android-16-2-unofficial-samsung-galaxy-a51-gms-custom-rom.4799447/)
- Odin: [URL](https://samfw.com/firmware/SM-A515F)
- Magisk APK: [URL](https://github.com/topjohnwu/Magisk/releases/tag/v31.1)

### Enter Download mode

1. Power off the phone.
2. Hold **Volume Up + Volume Down** while connecting the USB cable to a computer.
3. Release when the warning screen appears.
4. Press **Volume Up** to enter Download mode.

### Enter Recovery mode

For stock or TWRP recovery:

1. Power off the phone.
2. Hold **Volume Up + Side/Power key** until the recovery screen appears.
3. If a connection warning appears, follow the on-screen prompt.

### 1) Install official TWRP recovery

Download the SM-A515F TWRP recovery package from: [URL](https://twrp.me/samsung/samsunggalaxya51.html)

Verify that the recovery build is for **SM-A515F**, then follow the file's
official Odin or recovery installation instructions. Do not use TWRP for
another Samsung model or variant.

### 2) Download and flash PixelOS Android 16

Download the SM-A515F-compatible PixelOS ROM from: [URL](https://xdaforums.com/t/pixelos-android-16-2-unofficial-samsung-galaxy-a51-gms-custom-rom.4799447/)

1. Copy the ROM ZIP to the phone or a FAT32 USB storage device.
2. Boot into TWRP recovery.
3. Make a TWRP backup of the working setup.
4. Follow the ROM instructions to perform the required wipes.
5. Flash the PixelOS ZIP.
6. Reboot and confirm Android starts before installing Magisk or building a kernel.

### 3) Patch `boot.img` with Magisk and flash it with Odin

Download Magisk from: [URL](https://github.com/topjohnwu/Magisk/releases/tag/v31.1)

1. Extract `boot.img` from the exact PixelOS ROM package used for the phone.
2. Copy `boot.img` to the phone and install/open Magisk.
3. In Magisk, select **Install > Select and Patch a File**, then choose `boot.img`.
4. Copy the patched image back to the computer.
5. Package or rename the patched image according to the Odin workflow for the
   device and keep the stock `boot.img` available.
6. Enter Download mode, flash the patched boot image with Odin, and reboot.
7. Open Magisk and confirm that root access is active.

------------------------------------------------------------------------

## 1. Target device and software

| Item | Value |
| --- | --- |
| Device | Samsung Galaxy A51 |
| Model | SM-A515F |
| Codename | `a51` |
| SoC | Samsung Exynos9611 |
| Android ROM | PixelOS Android 16 |
| Android SDK | 36 |
| Kernel source | `Exynos9611Development/android_kernel_samsung_universal9611` |
| Kernel branch | `AOSP` |
| Kernel source commit | `23f87fb36310eee5e8ec5e27a3a0cd089209cbb4` |
| Kernel defconfig | `exynos9611-a51_defconfig` |
| Kernel version reported by phone | `4.14.364-openela-g23f87fb36310` |
| Kernel architecture | ARM64 |
| Kernel output | `out-baseline/arch/arm64/boot/Image` |
| NetHunter installer | `kali-nethunter-installer` |
| NetHunter Android target | Android 16 (`--sixteen`) |

The `lineage-23.2` branches used by the device-tree repositories are
source branches for those device trees. They do **not** mean that
LineageOS is installed; the target ROM is PixelOS Android 16.

## 2. Repository layout

The working directory used for the original build was:

``` text
~/android/nethunter-a51/
├── kernel/                         # Kernel source
├── device-a51/                     # A51 device tree
├── device-universal9611-common/    # Shared Exynos9611 device tree
├── out-baseline/                   # Baseline kernel build output
├── baseline-a51-artifacts.tar.gz   # Baseline artifact archive
└── kali-nethunter-installer/       # Kali NetHunter installer repository
```

Toolchain location:

``` text
~/android/toolchains/android-clang/clang-r563880c/bin
```

Use the same directory structure on another Linux/WSL machine if you
want to reuse the commands without editing paths.

## 3. Build environment

The original build was performed in WSL Ubuntu.

Install the required basic packages:

``` bash
sudo apt update
sudo apt install -y \
  build-essential \
  bc \
  bison \
  flex \
  git \
  make \
  python3 \
  perl \
  libssl-dev \
  libelf-dev \
  device-tree-compiler \
  cpio \
  rsync \
  unzip \
  zip \
  wget \
  curl
```

Check the environment:

``` bash
make --version
python3 --version
```

The original machine used GNU Make 4.4.1 and Python 3.14.4. Other
versions may work, but the exact environment is not guaranteed by this
record.

## 4. Clone source repositories

Create the workspace:

``` bash
mkdir -p ~/android/nethunter-a51
cd ~/android/nethunter-a51
```

Clone the kernel source and check out the exact source commit:

``` bash
git clone --branch AOSP \
  https://github.com/Exynos9611Development/android_kernel_samsung_universal9611.git \
  kernel

cd kernel
git checkout 23f87fb36310eee5e8ec5e27a3a0cd089209cbb4
cd ..
```

Clone the device trees:

``` bash
git clone --branch lineage-23.2 \
  https://github.com/Exynos9611Development/android_device_samsung_a51.git \
  device-a51

git clone --branch lineage-23.2 \
  https://github.com/Exynos9611Development/android_device_samsung_universal9611-common.git \
  device-universal9611-common
```

Record the exact revisions used:

``` bash
git -C kernel rev-parse HEAD
git -C device-a51 rev-parse HEAD
git -C device-universal9611-common rev-parse HEAD
```

The kernel commit above is confirmed. Record the two device-tree commit
IDs from the machine used for the build; do not assume their branches
will always point to the same commits.


## 5. Use the matching Android Clang toolchain

Install the Android and kernel build dependencies before compiling:

``` bash
sudo apt update
sudo apt install -y \
  build-essential \
  bc \
  bison \
  flex \
  git \
  make \
  python3 \
  python3-pip \
  python-is-python3 \
  perl \
  libssl-dev \
  libelf-dev \
  libncurses-dev \
  openssl \
  device-tree-compiler \
  cpio \
  rsync \
  unzip \
  zip \
  zlib1g-dev \
  liblz4-tool \
  lz4 \
  zstd \
  wget \
  curl \
  ca-certificates \
  tar
```

These packages provide the compiler, GNU build tools, Python environment,
compression tools, ELF/OpenSSL headers, device-tree compiler, and common
archive utilities needed by the kernel and NetHunter installer workflows.

An easy setup script is included in this repository as `setup-a51.sh`. Run it
from WSL Ubuntu to install dependencies, clone the sources, and bootstrap the
NetHunter installer:

``` bash
chmod +x ./setup-a51.sh
./setup-a51.sh
```

Use `./setup-a51.sh --help` for available options. Add `--build` to build the
baseline kernel. If the matching compiler is not present, the script downloads
and verifies the pinned AOSP Clang prebuilt described below. It does not flash
anything or create the NetHunter ZIP.

The running PixelOS kernel identified this compiler:

``` text
Android (14054515, +pgo, +bolt, +lto, +mlgo,
based on r563880c) clang version 21.0.0
LLVM revision 5e96669f06077099aa41290cdb4c5e6fa0f59349
LLD 21.0.0
```

The matching prebuilt belongs at:

``` text
~/android/toolchains/android-clang/clang-r563880c/bin
```

The toolchain was verified against the compiler identity reported by the
running phone. The exact prebuilt is published in the official AOSP
`android-17.0.0_r1` tag. The setup script downloads it automatically when
`--build` is used and the default toolchain directory is missing.

To install it manually in WSL Ubuntu:

``` bash
TOOLCHAIN_ROOT="$HOME/android/toolchains/android-clang/clang-r563880c"
mkdir -p "$TOOLCHAIN_ROOT"
curl --fail --location --retry 5 \
  "https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/tags/android-17.0.0_r1/clang-r563880c.tar.gz" \
  | tar -xz -C "$TOOLCHAIN_ROOT"
```

Then verify the extracted compiler before building:

``` bash
export TOOLCHAIN="$TOOLCHAIN_ROOT/bin"
"$TOOLCHAIN/clang" --version
"$TOOLCHAIN/ld.lld" --version
```

The Clang version output must identify `r563880c`. Do not silently substitute
the host Clang or a different Android Clang revision. The pinned archive is
large; make sure WSL has enough free disk space before downloading it.

Set the toolchain path:

``` bash
export TOOLCHAIN="$HOME/android/toolchains/android-clang/clang-r563880c/bin"
```

Verify the compiler:

``` bash
"$TOOLCHAIN/clang" --version
"$TOOLCHAIN/ld.lld" --version
```

The expected Clang/LLVM revision is:

``` text
5e96669f06077099aa41290cdb4c5e6fa0f59349
```

If the toolchain is stored elsewhere, update `TOOLCHAIN` accordingly.

## 6. Configure and build the baseline kernel

Go to the kernel source:

``` bash
cd ~/android/nethunter-a51/kernel
```

Set output directory and toolchain:

``` bash
export TOOLCHAIN="$HOME/android/toolchains/android-clang/clang-r563880c/bin"
export OUT="$HOME/android/nethunter-a51/out-baseline"

mkdir -p "$OUT"
```

Generate the A51 baseline configuration:

``` bash
make O="$OUT" ARCH=arm64 exynos9611-a51_defconfig
```

This uses the source tree's original A51 defconfig. Do not apply
NetHunter kernel patches or enable extra NetHunter config options when
reproducing the baseline build.

Build the kernel image, device trees, and modules:

``` bash
make -j2 O="$OUT" ARCH=arm64 \
  CC="$TOOLCHAIN/clang" \
  LD="$TOOLCHAIN/ld.lld" \
  AR="$TOOLCHAIN/llvm-ar" \
  NM="$TOOLCHAIN/llvm-nm" \
  OBJCOPY="$TOOLCHAIN/llvm-objcopy" \
  OBJDUMP="$TOOLCHAIN/llvm-objdump" \
  STRIP="$TOOLCHAIN/llvm-strip" \
  CROSS_COMPILE=aarch64-linux-android- \
  CLANG_TRIPLE=aarch64-linux-gnu- \
  Image dtbs modules
```

The original baseline build completed successfully. Its output included:

``` text
LD      vmlinux
SYSMAP  System.map
OBJCOPY  arch/arm64/boot/Image
Building modules, stage 2
MODPOST 0 modules
```

`MODPOST 0 modules` means this build did not produce separate loadable
kernel modules requiring packaging.

### Expected build artifacts

``` text
out-baseline/
├── .config
├── System.map
├── vmlinux
└── arch/arm64/boot/
    ├── Image
    └── dts/exynos/
        ├── exynos9610.dtb
        ├── exynos9611-a51_eur_open_00.dtbo
        ├── exynos9611-a51_eur_open_01.dtbo
        ├── exynos9611-a51_eur_open_03.dtbo
        └── exynos9611-a51_eur_open_07.dtbo
```

Check the outputs:

``` bash
ls -lh \
  "$OUT/arch/arm64/boot/Image" \
  "$OUT/arch/arm64/boot/dts/exynos/exynos9610.dtb" \
  "$OUT/System.map" \
  "$OUT/.config"
```

The raw `Image` is a kernel binary. It is **not** itself a flashable
boot image or NetHunter ZIP.

## 7. Archive the baseline build artifacts

The original workspace used this archive:

``` text
~/android/nethunter-a51/baseline-a51-artifacts.tar.gz
```

Recreate it with:

``` bash
cd ~/android/nethunter-a51

tar -czvf baseline-a51-artifacts.tar.gz \
  -C out-baseline \
  arch/arm64/boot/Image \
  arch/arm64/boot/dts/exynos/exynos9610.dtb \
  arch/arm64/boot/dts/exynos/exynos9611-a51_eur_open_00.dtbo \
  arch/arm64/boot/dts/exynos/exynos9611-a51_eur_open_01.dtbo \
  arch/arm64/boot/dts/exynos/exynos9611-a51_eur_open_03.dtbo \
  arch/arm64/boot/dts/exynos/exynos9611-a51_eur_open_07.dtbo \
  .config \
  System.map
```

This archive is a build-artifact/reference archive. It is **not** a
flashable installer.

## 8. Clone and bootstrap the Kali NetHunter installer

When using `setup-a51.sh`, cloning and bootstrap are performed automatically.
The script answers `n` to both optional bootstrap questions: full kernel
history and SSH authentication. If setting up manually, use these steps:

Clone the official installer repository:

``` bash
cd ~/android/nethunter-a51

git clone \
  https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-installer.git
```

Bootstrap its kernel repository and required files:

``` bash
cd ~/android/nethunter-a51/kali-nethunter-installer
./bootstrap.sh
```

During the original bootstrap: - The full Git history option was
declined. - The SSH option was declined. - The NetHunter kernel
repository was cloned into `kernels/`.

Check that the builder works:

``` bash
python3 build.py --help
```

The builder supports Android 16 using `--sixteen` and accepts a
registered kernel ID through `--kernel`.

## 9. Register the A51 kernel in the installer

Edit:

``` bash
nano kernels/devices.yml
```

Add this device entry at the same indentation level as the other
top-level device entries:

``` yaml
- a51:
    model: Samsung Galaxy A51 (SM-A515F)
    kernels:
      - id: a51-pixelos
        description: Samsung Galaxy A51 PixelOS Android 16
        kernelstring: A51 baseline kernel
        arch: arm64
        devicenames: a51
        boot_partition: /dev/block/by-name/boot
        slot_device: 0
        modules: 0
        versions:
          - android: sixteen
            linux: '4.14.364'
            description: PixelOS Android 16 baseline kernel
            author: Gopal
            source: https://github.com/Exynos9611Development/android_kernel_samsung_universal9611
```

Notes:

-   `a51-pixelos` is the installer kernel ID. Use this exact ID in the
    build command below.
-   The phone reported its boot partition as `/dev/block/by-name/boot`.
-   The device is treated as non-A/B (`slot_device: 0`) based on the
    device information collected.
-   `modules: 0` reflects the baseline build's `MODPOST 0 modules`
    result.
-   The Linux version field is `4.14.364`; the running kernel's full
    release string contains additional build suffixes.

Before building, confirm the registry contains the entry and that the
YAML parses correctly. Do not add a second duplicate `a51` top-level
entry if one already exists.

## 10. Copy the baseline kernel into the installer tree

Create the Android 16 kernel directory and copy the raw kernel image:

``` bash
cd ~/android/nethunter-a51/kali-nethunter-installer

mkdir -p kernels/sixteen/a51-pixelos

cp ~/android/nethunter-a51/out-baseline/arch/arm64/boot/Image \
  kernels/sixteen/a51-pixelos/Image
```

Verify:

``` bash
ls -lh kernels/sixteen/a51-pixelos/Image
```

The NetHunter installer repository's kernel README documents the
Android-version/device directory layout and accepts `Image` for ARM64
kernels.

### DTB and DTBO note --- do not improvise

The A51 device-tree configuration identifies: - Shared DTB:
`exynos9610.dtb` - A51 DTBO overlays: `exynos9611-a51_eur_open_00.dtbo`,
`_01.dtbo`, `_03.dtbo`, and `_07.dtbo`

The installer builder can copy optional `dtb.img` and `dtbo.img` files,
but it does not automatically assemble the four individual A51 DTBO
overlays into a correctly configured `dtbo.img`.

The phone's DTBO partition is `/dev/block/by-name/dtbo`. The checked-in
NetHunter AnyKernel patcher code originally used
`/dev/block/bootdevice/by-name/dtbo$SLOT`, which does not match the path
reported by this device.

For that reason, the initial baseline packaging procedure deliberately
does **not** copy a `dtbo.img` into the installer directory. It leaves
the phone's existing DTBO partition untouched. The AnyKernel boot
patcher extracts/repackages the existing boot image and uses the
supplied `Image` as the replacement kernel.

This is a packaging choice for the initial test, not proof that the
existing PixelOS DTBO is compatible with every future kernel build. If
the phone does not boot, restore the stock boot image first. Do not
randomly concatenate DTBO files or package an unverified DTBO image.

## 11. Build the full NetHunter package

From the installer repository:

``` bash
cd ~/android/nethunter-a51/kali-nethunter-installer

python3 build.py \
  --kernel a51-pixelos \
  --sixteen \
  --rootfs full \
  --force
```

This requests: - The registered `a51-pixelos` kernel. - Android 16
installer target. - Full Kali NetHunter root filesystem. - The kernel
installer/boot-patcher (the default unless `--no-installer` is
specified).

`--force` permits building a device/kernel combination even if the
builder's recommendation checks would otherwise prevent it. It does not
make an untested image safe.

Wait for the build to finish and check its final output for errors. Do
not treat a partially generated ZIP as a successful build.

Find generated ZIP files:

``` bash
find . -maxdepth 4 -type f -name '*.zip' -printf '%p  %k KB\n'
```

The exact output filename/location should be taken from the build's
output and verified on the machine. Do not assume a ZIP exists merely
because the command was started.

## 12. Back up the phone before flashing

The device is rooted and the original boot and DTBO partitions were
identified as:

``` text
boot  -> /dev/block/sda12
dtbo  -> /dev/block/sda10
```

On the phone, use a root shell:

``` bash
su

dd if=/dev/block/by-name/boot \
   of=/sdcard/boot-pixelos-stock.img \
   bs=4M

dd if=/dev/block/by-name/dtbo \
   of=/sdcard/dtbo-pixelos-stock.img \
   bs=4M

sha256sum /sdcard/boot-pixelos-stock.img
sha256sum /sdcard/dtbo-pixelos-stock.img

ls -lh /sdcard/boot-pixelos-stock.img \
       /sdcard/dtbo-pixelos-stock.img
```

Transfer both files off the phone and keep at least one copy somewhere
other than the phone. Record the SHA-256 hashes.

**Do not flash unless both backups exist, have plausible non-zero sizes,
and have been copied safely off-device.**

## 13. Flashing and first boot test

The package is not considered validated until this test succeeds.

1.  Confirm the ZIP is the newly built A51 package, not a generic
    NetHunter ZIP.
2.  Keep the stock boot and DTBO backups available on the computer.
3.  Flash the generated ZIP using a compatible recovery/installer method
    for the device and ROM.
4.  Do not flash a separate DTBO image as part of this baseline test.
5.  Reboot and allow the device time to complete its first boot.
6.  Confirm Android starts, root remains available, and the kernel
    release matches the expected build.

After boot, run:

``` bash
su
uname -a
uname -r
```

Expected kernel release should correspond to the compiled source, with
the exact suffix depending on the build environment.

Also verify: - Wi-Fi and mobile connectivity. - Touchscreen, display,
audio, and sensors. - USB connection and charging. - Root access. -
Recovery access, if applicable.

Only after this test succeeds should the repository/documentation label
the package as a **working A51 NetHunter baseline**.

## 14. Recovery if the new kernel does not boot

If Android fails to boot, restore the stock boot image from a working
recovery or another supported rooted recovery environment.

Example command from a root shell, **only after confirming the backup
file is present and the target partition is correct**:

``` bash
su
dd if=/sdcard/boot-pixelos-stock.img \
   of=/dev/block/by-name/boot \
   bs=4M

sync
```

Then reboot.

The baseline package procedure above does not intentionally write DTBO.
If DTBO was changed separately, restore its backup as well:

``` bash
su
dd if=/sdcard/dtbo-pixelos-stock.img \
   of=/dev/block/by-name/dtbo \
   bs=4M

sync
```

If recovery is not possible, use the correct stock firmware for the
exact SM-A515F variant and follow the device-specific stock firmware
restoration procedure. A full stock ROM reinstall is a last resort, not
the normal first recovery action.

**Never restore a boot or DTBO image from a different device variant or
unrelated firmware build.**

## 15. Reproducing on another machine

For a clean second machine:

1.  Install WSL2/Ubuntu or a suitable Linux distribution.
2.  Install the build dependencies from Section 4.
3.  Recreate the workspace and clone the exact kernel/device-tree
    revisions from Section 3.
4.  Obtain the exact AOSP Clang toolchain revision from Section 5.
5.  Build the baseline kernel using Section 6.
6.  Clone and bootstrap the NetHunter installer using Section 8.
7.  Register the A51 entry using Section 9.
8.  Copy `Image` using Section 10.
9.  Build the full NetHunter package using Section 11.
10. Back up the target phone and follow Sections 12--14.

For repeatability, commit: - This README. - The A51 device registry
entry (or a small patch containing it). - A record of the exact kernel
and device-tree Git commit IDs. - The build configuration `.config` or a
copy of the baseline artifact archive, if repository size/policy
permits.

Do not commit proprietary firmware, private signing keys, personal
backups, or large generated binaries unless the repository intentionally
stores build artifacts.

## 16. Known limitations and current validation state

| Item | State |
| --- | --- |
| Kernel source commit identified | Confirmed |
| Matching Clang/LLD revision identified | Confirmed |
| A51 baseline defconfig generated | Confirmed |
| Baseline `Image`, DTB and DTBO build | Successful |
| Baseline build produced separate modules | No (`MODPOST 0 modules`) |
| NetHunter installer cloned and bootstrapped | Confirmed |
| Installer builder help runs | Confirmed |
| A51 registry entry | Proposed procedure; validate in local tree |
| A51 Android 16 NetHunter ZIP | Not yet confirmed built successfully |
| Boot-patcher behavior on this exact phone | Not yet device-tested |
| DTBO flashing | Deliberately excluded from initial baseline package |
| First boot after flashing | Not yet validated |
| NetHunter-specific kernel features | Not added |

### Important future work

After the baseline package boots successfully, NetHunter kernel features
can be evaluated separately. Do not mix those changes into the baseline
build; keeping the baseline known-good makes troubleshooting and
rollback much easier.
