# Android patch series for the Aurora kernel

## Audit outcome (2026-12-01, aurora_defconfig @ cafee219, kernel 7.0.13)

**Most planned slots are unnecessary.** The Aurora kernel already ships:

- `CONFIG_ANDROID_BINDER_IPC=y` + `CONFIG_ANDROID_BINDERFS=y` (Aurora
  supports Waydroid, so Binder is a native feature — slots 0001/0002
  obviated entirely)
- SELinux + bootparam, USER_NS, MEMCG, CGROUP_BPF/FREEZER/DEVICE/CPUACCT
- PSI enabled, DMA-BUF heaps (+system heap), BLK_DEV_DM + DM_INIT
- devtmpfs(+mount), ext4, hardened usercopy, fortify, DRM

## Real delta — config only, no source patches needed yet

Slot 0007 (`j313-android-config`) is implemented as the Kconfig fragment
`configs/asahidroid_j313.fragment`:

- `EROFS_FS=m` → `y` (first-stage mount precedes module loading)
- `OVERLAY_FS=m` → `y`
- `DM_VERITY=m` → `y`, `DM_CRYPT=m` → `y`, `BLK_DEV_DM_BUILTIN=y`
- `IKCONFIG=y` + `IKCONFIG_PROC=y` (runtime VINTF kernel checks)

## Remaining patch slots — only if source changes prove necessary

| Slot | Intent | Status |
|---|---|---|
| 0001/0002 binder/binderfs | — | **not needed** (upstream) |
| 0003 namespace-support | cgroup/ns gaps vs Android | audit: none found |
| 0004 security-config | SELinux/LSM gaps | audit: none found |
| 0005 dmabuf-support | heap config | audit: none found |
| 0006 sync-support | sync_file plumbing | implied; verify post-merge |
| 0007 j313-android-config | J313 deltas | **done via Kconfig fragment** |

Upstream strategy:

- Base: pinned `aurora-silicon/linux` @ cafee219 (see manifest/pinned-revisions.xml)
- Branch: `aurora-android/j313`
- Carry the minimal delta; rebase on Aurora updates; never replace the
  Aurora kernel with a generic Android Common Kernel — Apple Silicon
  support lives in Aurora's tree.
