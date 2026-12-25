#!/usr/bin/env bash
set -euo pipefail

WORKDIR="$HOME/android/nethunter-a51"
KERNEL_COMMIT="23f87fb36310eee5e8ec5e27a3a0cd089209cbb4"
KERNEL_URL="https://github.com/Exynos9611Development/android_kernel_samsung_universal9611.git"
A51_DEVICE_URL="https://github.com/Exynos9611Development/android_device_samsung_a51.git"
COMMON_DEVICE_URL="https://github.com/Exynos9611Development/android_device_samsung_universal9611-common.git"
INSTALLER_URL="https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-installer.git"
SKIP_PACKAGES=false
SKIP_CLONES=false
BUILD_BASELINE=false
TOOLCHAIN=""

usage() {
  cat <<EOF
Usage: ./setup-a51.sh [options]

Options:
  --workdir PATH       Workspace directory (default: $WORKDIR)
  --toolchain PATH     Path to clang-r563880c/bin
  --skip-packages      Do not install Ubuntu packages
  --skip-clones        Do not clone or update source repositories
  --build              Build the baseline Image, DTBs, and modules
  -h, --help           Show this help

Example:
  ./setup-a51.sh --toolchain "$HOME/android/toolchains/android-clang/clang-r563880c/bin"
  ./setup-a51.sh --toolchain /path/to/clang-r563880c/bin --build
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --workdir) WORKDIR="$2"; shift 2 ;;
    --toolchain) TOOLCHAIN="$2"; shift 2 ;;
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
  echo "[1/4] Installing build dependencies..."
  sudo apt update
  sudo apt install -y \
    build-essential bc bison flex git make python3 python3-pip python-is-python3 \
    perl libssl-dev libelf-dev libncurses-dev openssl device-tree-compiler cpio \
    rsync unzip zip zlib1g-dev lz4 zstd wget curl ca-certificates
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
  echo "[2/4] Cloning kernel and device sources..."
  clone_repo "$KERNEL_URL" "$WORKDIR/kernel" "AOSP"
  git -C "$WORKDIR/kernel" checkout "$KERNEL_COMMIT"

  clone_repo "$A51_DEVICE_URL" "$WORKDIR/device-a51" "lineage-23.2"
  clone_repo "$COMMON_DEVICE_URL" "$WORKDIR/device-universal9611-common" "lineage-23.2"

  echo "[3/4] Cloning the NetHunter installer..."
  clone_repo "$INSTALLER_URL" "$WORKDIR/kali-nethunter-installer"
fi

INSTALLER_DIR="$WORKDIR/kali-nethunter-installer"
if [[ -x "$INSTALLER_DIR/bootstrap.sh" ]]; then
  if [[ -d "$INSTALLER_DIR/kernels" ]]; then
    echo "[4/5] NetHunter kernels directory already exists; skipping bootstrap."
  else
    echo "[4/5] Bootstrapping NetHunter installer."
    echo "      Default answers: no full kernel history, no SSH authentication."
    (cd "$INSTALLER_DIR" && printf 'n\nn\n' | ./bootstrap.sh)
  fi
else
  echo "[4/5] NetHunter bootstrap skipped; installer or bootstrap.sh is missing."
fi

if [[ -n "$TOOLCHAIN" ]]; then
  if [[ ! -x "$TOOLCHAIN/clang" || ! -x "$TOOLCHAIN/ld.lld" ]]; then
    echo "Toolchain not found or incomplete: $TOOLCHAIN" >&2
    echo "Pass the directory containing clang and ld.lld with --toolchain." >&2
    exit 1
  fi

  "$TOOLCHAIN/clang" --version
  "$TOOLCHAIN/ld.lld" --version
fi

cat > "$WORKDIR/setup-a51-env.sh" <<EOF
export TOOLCHAIN="${TOOLCHAIN:-$HOME/android/toolchains/android-clang/clang-r563880c/bin}"
export OUT="$WORKDIR/out-baseline"
EOF

if [[ "$BUILD_BASELINE" == true ]]; then
  echo "[5/5] Building the baseline kernel..."
  source "$WORKDIR/setup-a51-env.sh"

  if [[ ! -x "$TOOLCHAIN/clang" || ! -x "$TOOLCHAIN/ld.lld" ]]; then
    echo "Use --toolchain to provide the matching r563880c Android Clang toolchain." >&2
    exit 1
  fi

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
