#!/usr/bin/env bash
# build-kernel.sh — Build the Android-targeted Aurora kernel for J313.
#
# Steps:
#   1. Verify upstream checkout exists (upstream)
#   2. Apply the Android patch series (android-patches/, if any apply)
#   3. Merge the Android config fragment onto the J313 defconfig
#   4. Cross-compile Image + dtbs into build/
#
# Requires: aarch64 cross toolchain (ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-)

set -euo pipefail

KROOT="${KROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# Source tree: manifest path is upstream; override with
# UPSTREAM=/path for a manual checkout (e.g. the pinned audit tree).
UPSTREAM="${UPSTREAM:-${KROOT}/upstream}"
FRAGMENT="${KROOT}/configs/apple_m1.fragment"
PATCHES="${KROOT}/patches"
# Out dir: must be on a case-sensitive filesystem — kernel builds emit
# case-colliding objects (xt_dscp.o vs xt_DSCP.o). On macOS point OUT at a
# container-local path and copy artifacts back afterwards.
OUT="${OUT:-${KROOT}/build}"

ARCH="${ARCH:-arm64}"
JOBS="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu)}"

# Toolchain: LLVM=1 selects clang + ld.lld + llvm binutils. Required — the
# fragment enables CONFIG_CFI (kCFI) + CONFIG_SHADOW_CALL_STACK, both
# clang-only. On x86_64 hosts add CROSS_COMPILE=aarch64-linux-gnu-.
LLVM="${LLVM:-1}"
CROSS_COMPILE="${CROSS_COMPILE:-}"
TOOLCHAIN_ARGS=(LLVM="$LLVM" LLVM_IAS=1)
[[ -n "$CROSS_COMPILE" ]] && TOOLCHAIN_ARGS+=(CROSS_COMPILE="$CROSS_COMPILE")

[[ -d "$UPSTREAM" ]] || {
    echo "error: $UPSTREAM missing — run './scripts/sync-upstream.sh' first" >&2
    exit 2
}

mkdir -p "$OUT"

echo "==> preparing defconfig (aurora_defconfig — the shipped J313 config)"
make -C "$UPSTREAM" ARCH="$ARCH" O="$OUT" "${TOOLCHAIN_ARGS[@]}" aurora_defconfig

echo "==> merging Android config fragment"
"${UPSTREAM}/scripts/kconfig/merge_config.sh" \
    -m -O "$OUT" "$OUT/.config" "$FRAGMENT"
make -C "$UPSTREAM" ARCH="$ARCH" O="$OUT" "${TOOLCHAIN_ARGS[@]}" olddefconfig

if compgen -G "$PATCHES/*.patch" > /dev/null; then
    echo "==> applying Android patch series"
    ( cd "$UPSTREAM" && for p in "$PATCHES"/*.patch; do
        git apply --check "$p" && git apply "$p" \
            || { echo "patch failed: $p" >&2; exit 1; }
    done )
else
    echo "==> no Android patches to apply (audit config first)"
fi

echo "==> building Image + dtbs (j${JOBS})"
make -C "$UPSTREAM" ARCH="$ARCH" O="$OUT" \
    "${TOOLCHAIN_ARGS[@]}" -j"$JOBS" Image dtbs modules

mkdir -p "$OUT/dtbs"
find "$OUT/arch/arm64/boot/dts" -name '*.dtb' -exec cp {} "$OUT/dtbs/" \;

echo "==> done:"
echo "    kernel: $OUT/arch/arm64/boot/Image"
echo "    dtbs:   $OUT/dtbs/"
echo
echo "next: kernel/aurora/scripts/audit-kernel-config.sh $OUT/.config"
