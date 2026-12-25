#!/usr/bin/env bash
set -euo pipefail

WORKDIR="$HOME/android/nethunter-a51"
KERNEL_COMMIT="23f87fb36310eee5e8ec5e27a3a0cd089209cbb4"
KERNEL_URL="https://github.com/Exynos9611Development/android_kernel_samsung_universal9611.git"
A51_DEVICE_URL="https://github.com/Exynos9611Development/android_device_samsung_a51.git"
COMMON_DEVICE_URL="https://github.com/Exynos9611Development/android_device_samsung_universal9611-common.git"
INSTALLER_URL="https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-installer.git"
TOOLCHAIN_PARENT="$HOME/android/toolchains/android-clang"
TOOLCHAIN_ARCHIVE_URL="https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/tags/android-17.0.0_r1/clang-r563880c.tar.gz"
TOOLCHAIN_REVISION="r563880c"
SKIP_PACKAGES=false
SKIP_CLONES=false
BUILD_BASELINE=false
TOOLCHAIN=""
TOOLCHAIN_WAS_SET=false

usage() {
  cat <<EOF
Usage: ./setup-a51.sh [options]

Options:
  --workdir PATH       Workspace directory (default: $WORKDIR)
  --toolchain PATH     Use an existing clang-r563880c/bin directory
  --skip-packages      Do not install Ubuntu packages
  --skip-clones        Do not clone or update source repositories
  --build              Build the baseline Image, DTBs, and modules
  -h, --help           Show this help

Example:
  ./setup-a51.sh --build
  ./setup-a51.sh --toolchain /path/to/clang-r563880c/bin --build
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --workdir) WORKDIR="$2"; shift 2 ;;
    --toolchain) TOOLCHAIN="$2"; TOOLCHAIN_WAS_SET=true; shift 2 ;;
    --skip-packages) SKIP_PACKAGES=true; shift ;;
    --skip-clones) SKIP_CLONES=true; shift ;;
    --build) BUILD_BASELINE=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "This script is intended for Ubuntu or WSL2 Ubuntu." >&2
  exit 1
fi

if [[ "$SKIP_PACKAGES" == false ]]; then
  echo "[1/5] Installing build dependencies..."
  sudo apt update
  sudo apt install -y \
    build-essential bc bison flex git make python3 python3-pip python-is-python3 \
    perl libssl-dev libelf-dev libncurses-dev openssl device-tree-compiler cpio \
    rsync unzip zip zlib1g-dev lz4 zstd wget curl ca-certificates tar
fi

mkdir -p "$WORKDIR"

clone_repo() {
  local repo_url="$1"
  local destination="$2"
  local branch="${3:-}"

  if [[ -d "$destination/.git" ]]; then
    echo "Repository already present: $destination"
  elif [[ -n "$branch" ]]; then
    git clone --branch "$branch" "$repo_url" "$destination"
  else
    git clone "$repo_url" "$destination"
  fi
}

if [[ "$SKIP_CLONES" == false ]]; then
  echo "[2/5] Cloning kernel and device sources..."
  clone_repo "$KERNEL_URL" "$WORKDIR/kernel" "AOSP"
  git -C "$WORKDIR/kernel" checkout "$KERNEL_COMMIT"

  clone_repo "$A51_DEVICE_URL" "$WORKDIR/device-a51" "lineage-23.2"
  clone_repo "$COMMON_DEVICE_URL" "$WORKDIR/device-universal9611-common" "lineage-23.2"

  echo "Cloning the NetHunter installer..."
  clone_repo "$INSTALLER_URL" "$WORKDIR/kali-nethunter-installer"
fi

INSTALLER_DIR="$WORKDIR/kali-nethunter-installer"
if [[ -x "$INSTALLER_DIR/bootstrap.sh" ]]; then
  if [[ -d "$INSTALLER_DIR/kernels" ]]; then
    echo "[3/5] NetHunter kernels directory already exists; skipping bootstrap."
  else
    echo "[3/5] Bootstrapping NetHunter installer."
    echo "      Default answers: no full kernel history, no SSH authentication."
    (cd "$INSTALLER_DIR" && printf 'n\nn\n' | ./bootstrap.sh)
  fi
else
  echo "[3/5] NetHunter bootstrap skipped; installer or bootstrap.sh is missing."
fi

if [[ "$BUILD_BASELINE" == true ]]; then
  echo "[4/5] Checking the Android Clang toolchain..."
fi

verify_toolchain() {
  if [[ ! -x "$TOOLCHAIN/clang" || ! -x "$TOOLCHAIN/ld.lld" ]]; then
    echo "Clang toolchain not found or incomplete: $TOOLCHAIN" >&2
    return 1
  fi

  local compiler_version
  compiler_version="$("$TOOLCHAIN/clang" --version)"
  if [[ "$compiler_version" != *"$TOOLCHAIN_REVISION"* ]]; then
    echo "Expected Android Clang $TOOLCHAIN_REVISION, but found:" >&2
    echo "$compiler_version" >&2
    return 1
  fi

  echo "$compiler_version"
  "$TOOLCHAIN/ld.lld" --version
}

install_toolchain() {
  local target_dir="$TOOLCHAIN_PARENT/clang-r563880c"
  local temp_dir

  if [[ -e "$target_dir" ]]; then
    echo "Toolchain destination exists but is incomplete: $target_dir" >&2
    echo "Inspect it or choose another path with --toolchain." >&2
    return 1
  fi

  mkdir -p "$TOOLCHAIN_PARENT"
  temp_dir="$(mktemp -d "$TOOLCHAIN_PARENT/.clang-r563880c.XXXXXX")"
  echo "Downloading official AOSP Clang $TOOLCHAIN_REVISION. This is a large archive."

  if ! curl --fail --location --retry 5 --retry-delay 3 "$TOOLCHAIN_ARCHIVE_URL" | tar -xz -C "$temp_dir"; then
    rm -rf -- "$temp_dir"
    echo "Failed to download or extract the AOSP Clang archive." >&2
    return 1
  fi

  TOOLCHAIN="$temp_dir/bin"
  if ! verify_toolchain; then
    rm -rf -- "$temp_dir"
    echo "Downloaded toolchain did not match $TOOLCHAIN_REVISION." >&2
    return 1
  fi

  mv "$temp_dir" "$target_dir"
  TOOLCHAIN="$target_dir/bin"
  echo "Installed toolchain at: $TOOLCHAIN"
}

if [[ -z "$TOOLCHAIN" && "$BUILD_BASELINE" == true ]]; then
  TOOLCHAIN="$TOOLCHAIN_PARENT/clang-r563880c/bin"
fi

if [[ -n "$TOOLCHAIN" ]] && ! verify_toolchain; then
  if [[ "$TOOLCHAIN_WAS_SET" == true ]]; then
    echo "The --toolchain path must contain the matching Android Clang $TOOLCHAIN_REVISION." >&2
    exit 1
  elif [[ "$BUILD_BASELINE" == true ]]; then
    if ! install_toolchain; then
      exit 1
    fi
  else
    exit 1
  fi
fi

cat > "$WORKDIR/setup-a51-env.sh" <<EOF
export TOOLCHAIN="${TOOLCHAIN:-$HOME/android/toolchains/android-clang/clang-r563880c/bin}"
export OUT="$WORKDIR/out-baseline"
EOF

if [[ "$BUILD_BASELINE" == true ]]; then
  echo "[5/5] Building the baseline kernel..."
  source "$WORKDIR/setup-a51-env.sh"

  mkdir -p "$OUT"
  make -C "$WORKDIR/kernel" O="$OUT" ARCH=arm64 exynos9611-a51_defconfig
  make -C "$WORKDIR/kernel" -j"$(nproc)" O="$OUT" ARCH=arm64 \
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
else
  echo "[5/5] Setup complete. Baseline build was not requested."
fi

cat <<EOF

Workspace: $WORKDIR
Environment: source "$WORKDIR/setup-a51-env.sh"
Kernel source commit:
EOF
git -C "$WORKDIR/kernel" rev-parse HEAD

cat <<EOF

Recorded device-tree revisions:
$(git -C "$WORKDIR/device-a51" rev-parse HEAD)
$(git -C "$WORKDIR/device-universal9611-common" rev-parse HEAD)

Next steps:
  1. Source the environment file.
  2. Follow README.md sections 9-14 before flashing.
  3. Do not flash until stock boot and DTBO backups exist and the package has been boot-tested.
EOF
