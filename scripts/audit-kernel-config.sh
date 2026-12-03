#!/usr/bin/env bash
# audit-kernel-config.sh — First-task #1: kernel compatibility audit.
#
# Compares the pinned Aurora kernel's J313 config against the Android
# requirements in configs/apple_m1.fragment. Produces a report of
# which required symbols are present, missing, or renamed.
#
# Usage:
#   audit-kernel-config.sh [path/to/.config]
#
# If no config is given, looks for:
#   upstream/.config, or
#   /proc/config.gz on the target (when run on-device)

set -euo pipefail

KROOT="${KROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# Override FRAGMENT to audit against a different requirement set, e.g.:
#   FRAGMENT=external/android-base.config audit-kernel-config.sh ...
FRAGMENT="${FRAGMENT:-${KROOT}/configs/apple_m1.fragment}"
UPSTREAM="${KROOT}/upstream"

config_file="${1:-}"
if [[ -z "$config_file" ]]; then
    if [[ -f "${UPSTREAM}/.config" ]]; then
        config_file="${UPSTREAM}/.config"
    elif [[ -f /proc/config.gz ]]; then
        config_file="/proc/config.gz"
    else
        echo "error: no kernel config found (pass a path, or run scripts/build-kernel.sh first)" >&2
        exit 2
    fi
fi

if [[ "$config_file" == *.gz ]]; then
    read_cfg() { zcat "$config_file"; }
else
    read_cfg() { cat "$config_file"; }
fi

tmp_cfg="$(mktemp)"
trap 'rm -f "$tmp_cfg"' EXIT
read_cfg > "$tmp_cfg"

# Detect defconfig-style input: a minimal defconfig only lists non-default
# values (few "not set" lines), so an absent symbol may be enabled by
# default rather than missing. A full .config lists everything.
total_lines=$(grep -c '^CONFIG_\|^# CONFIG_' "$tmp_cfg" || true)
unset_lines=$(grep -c '^# CONFIG_.* is not set' "$tmp_cfg" || true)
is_defconfig=0
if (( total_lines > 0 && unset_lines * 100 / total_lines < 15 )); then
    is_defconfig=1
fi

missing=()
present=()
unset_syms=()
implied=()
violations=()
unset_ok=()

while IFS= read -r line; do
    # Required-unset entries: "# CONFIG_X is not set" in the fragment
    if [[ "$line" =~ ^#[[:space:]]+CONFIG_([A-Z0-9_]+)[[:space:]]+is[[:space:]]+not[[:space:]]+set ]]; then
        sym="CONFIG_${BASH_REMATCH[1]}"
        if grep -qE "^${sym}=[ym]" "$tmp_cfg"; then
            violations+=("$sym (must be unset, is $(grep -E "^${sym}=" "$tmp_cfg" | head -1 | cut -d= -f2-))")
        else
            unset_ok+=("$sym")
        fi
        continue
    fi

    [[ "$line" =~ ^CONFIG_([A-Z0-9_]+)=(.*)$ ]] || continue
    sym="CONFIG_${BASH_REMATCH[1]}"
    want="${BASH_REMATCH[2]}"

    if grep -qE "^${sym}=" "$tmp_cfg"; then
        have="$(grep -E "^${sym}=" "$tmp_cfg" | head -1 | cut -d= -f2-)"
        if [[ "$have" == "$want" || ( "$want" == "y" && "$have" == "m" ) ]]; then
            present+=("$sym=$have")
        else
            missing+=("$sym (want ${want}, have ${have})")
        fi
    elif grep -qE "^# ${sym} is not set" "$tmp_cfg"; then
        unset_syms+=("$sym")
    elif (( is_defconfig )); then
        implied+=("$sym (not in defconfig — likely default-enabled; verify after olddefconfig)")
    else
        missing+=("$sym (absent — renamed or never existed?)")
    fi
done < "$FRAGMENT"

echo "=== Aurora kernel ↔ Android config audit ==="
echo "config: ${config_file}"
if (( is_defconfig )); then
    echo "input: minimal defconfig (absent symbols may be default-enabled)"
else
    echo "input: full .config"
fi
echo
echo "--- present (${#present[@]}) ---"
printf '%s\n' "${present[@]:-none}"
echo
echo "--- required but explicitly not set (${#unset_syms[@]}) ---"
printf '%s\n' "${unset_syms[@]:-none}"
echo
if (( ${#unset_ok[@]} || ${#violations[@]} )); then
    echo "--- required-unset: correctly absent (${#unset_ok[@]}) ---"
    printf '%s\n' "${unset_ok[@]:-none}"
    echo
    echo "--- required-unset: VIOLATIONS (${#violations[@]}) ---"
    printf '%s\n' "${violations[@]:-none}"
    echo
fi
if (( is_defconfig )); then
    echo "--- implied by default (${#implied[@]}) ---"
    printf '%s\n' "${implied[@]:-none}"
    echo
fi
echo "--- missing / mismatched (${#missing[@]}) ---"
printf '%s\n' "${missing[@]:-none}"
echo
if (( ${#missing[@]} || ${#unset_syms[@]} || ${#violations[@]} )); then
    echo "ACTION: ${#missing[@]} mismatched, ${#unset_syms[@]} unset, ${#violations[@]} forbidden-set — see docs/COMPATIBILITY.md"
    exit 1
elif (( is_defconfig )); then
    echo "PASS (defconfig-level): no explicit conflicts; confirm implied symbols post-merge"
else
    echo "PASS: all fragment requirements satisfied"
fi
