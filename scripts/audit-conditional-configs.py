#!/usr/bin/env python3
"""Audit a .config against Google's android-base-conditional.xml.

Each <group> in the XML carries <conditions> — the group's <config>
requirements apply only when every condition matches the audited config
(e.g. the ARM64 group applies iff CONFIG_ARM64=y).

Usage:
    audit-conditional-configs.py <.config> [conditional.xml]
"""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
DEFAULT_XML = ROOT / "kernel/aurora/configs/android16-base-conditional.xml"

# Symbols the XML requires but which kernel 7.0 renamed or made
# unconditional — satisfying equivalent (if any) is checked instead.
RENAMED = {
    # kCFI renamed in 7.0; CFI_CLANG is now a transitional no-op
    "CONFIG_CFI_CLANG": "CONFIG_CFI",
    # PAN is unconditional on arm64 in 7.0 — symbol removed entirely
    "CONFIG_ARM64_PAN": None,
}


def load_config(path):
    """Parse .config -> {symbol: 'y'|'m'|value}. Unset symbols omitted."""
    cfg = {}
    for line in open(path):
        m = re.match(r"(CONFIG_\w+)=(.*)", line.strip())
        if m:
            cfg[m.group(1)] = m.group(2).strip()
    return cfg


def norm_bool(v):
    if v in ("y", "m"):
        return v
    try:
        return "y" if int(v, 0) else "n"
    except (ValueError, TypeError):
        return v


def matches(cfg, key, type_, value):
    have = cfg.get(key)
    if type_ == "bool":
        want_y = value == "y"
        if want_y:
            return have in ("y", "m")
        return have is None or norm_bool(have) == "n"
    if type_ == "tristate":
        return norm_bool(have) == norm_bool(value) or (value == "y" and have == "m")
    if type_ == "int":
        try:
            return int(have, 0) >= int(value, 0) if have is not None else False
        except ValueError:
            return False
    if type_ == "string":
        return have == f'"{value}"' or have == value
    return have == value


def main():
    cfg_path = sys.argv[1] if len(sys.argv) > 1 else None
    xml_path = Path(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_XML
    if not cfg_path:
        sys.exit(__doc__)
    cfg = load_config(cfg_path)

    # The file is an XML fragment (top-level <kernel/> + sibling <group>s),
    # not a document — wrap it in a synthetic root before parsing.
    root = ET.fromstring(f"<wrap>{xml_path.read_text()}</wrap>")
    failures, skipped_groups, applied = [], [], 0
    for group in root.iter("group"):
        conds = group.find("conditions")
        cond_list = list(conds) if conds is not None else []
        cond_ok = all(
            matches(cfg, c.findtext("key"), c.get("type", "bool"), c.findtext("value") or "")
            for c in cond_list
        )
        if not cond_ok:
            keys = [c.findtext("key") for c in cond_list]
            skipped_groups.append("+".join(keys))
            continue

    applied_ok, applied_na = [], []
    for group in root.iter("group"):
        conds = group.find("conditions")
        cond_list = list(conds) if conds is not None else []
        cond_ok = all(
            matches(cfg, c.findtext("key"), c.get("type", "bool"), c.findtext("value") or "")
            for c in cond_list
        )
        if not cond_ok:
            continue
        applied += 1
        for c in group.findall("config"):
            key, type_ = c.findtext("key"), c.get("type", "bool")
            val = c.findtext("value") or ""
            if matches(cfg, key, type_, val):
                applied_ok.append(key)
                continue
            if key in RENAMED:
                equiv = RENAMED[key]
                if equiv is None:
                    applied_na.append(f"{key} (removed in 7.0 — unconditional)")
                elif matches(cfg, equiv, type_, val):
                    applied_na.append(f"{key} → {equiv}={cfg.get(equiv)}")
                else:
                    failures.append(f"{key} (want {type_}={val}; renamed {equiv} have {cfg.get(equiv, '<unset>')})")
            else:
                have = cfg.get(key, "<unset>")
                failures.append(f"{key} (want {type_}={val}, have {have})")

    print(f"config: {cfg_path}")
    print(f"groups applied: {applied}, skipped (conditions unmet): {skipped_groups}")
    print(f"requirements satisfied directly: {len(applied_ok)}")
    print(f"satisfied via 7.0 rename/unconditional ({len(applied_na)}):")
    for f in applied_na:
        print(f"  {f}")
    print(f"conditional requirements failing: {len(failures)}")
    for f in failures:
        print(f"  {f}")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
