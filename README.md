# evox-kernel-apple-m1

Android-targeted kernel configuration, patches and build tooling for
Apple Silicon Macs running Evolution X — initial target M1 MacBook Air
(j313/t8103). The kernel **source** is
[aurora-silicon/linux](https://github.com/aurora-silicon/linux) at the
commit pinned in `kernel.pin`; this repo carries only the delta.

## What's here

```
configs/
  apple_m1.fragment            Android Kconfig delta (binder, ashmem/ion,
                               dm-snapshot/dm-verity, SELinux, kCFI...)
  apple_m1_golden.config       last-known-good fully merged config
  android16-base.config        Google's GKI base requirement reference
                               (Android 17 base TBD — update when
                               kernel/common android17 branches publish)
  android16-base-conditional.xml
patches/                       Android-specific patch series (slots)
scripts/
  sync-upstream.sh             clone/fetch pinned kernel source
  build-kernel.sh              merge fragment, cross-compile Image+dtbs
  audit-kernel-config.sh       verify merged config vs Android reqs
  audit-conditional-configs.py conditional-config audit
kernel.pin                     pinned aurora-silicon/linux commit
```

## Build

Runs on any Linux aarch64/x86_64 host with clang (LLVM=1 required —
fragment enables kCFI + SHADOW_CALL_STACK) — locally in a container or
in the cloud via evox-build-infra:

```sh
scripts/sync-upstream.sh     # fetch pinned source into upstream/
scripts/build-kernel.sh      # → build/arch/arm64/boot/Image + dtbs
scripts/audit-kernel-config.sh build/arch/arm64/boot/.config
```

The kernel is **not** built inside the Android tree. Output artifacts
are staged into the device build by the orchestrator in evox-build-infra.

## Android 17 notes

- Kernel version follows Aurora's working M1 kernel and the Android
  branch's requirements — not an arbitrary newer Linux.
- Android 16 base configs are carried as reference; Google's
  android17 kernel/common branches need checking when published.
