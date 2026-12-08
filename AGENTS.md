# AGENTS — kernel build

Source is NOT here — it's aurora-silicon/linux at the commit in `kernel.pin`.
This repo carries the delta: `configs/apple_m1.fragment`, golden config, patches, tooling.

## Build (Linux machine or VM — not macOS)
```sh
# inside a linux checkout at kernel.pin:
# apply fragment over asahi defconfig, then:
make ARCH=arm64 LLVM=1 -j$(nproc)   # cross or native arm64
# artifact: arch/arm64/boot/Image -> ESP evox/Image
```
Check `tools/` here for the exact scripted flow; `configs/apple_m1_golden.config`
is the last-known-good merge if fragment application breaks.

## Rules
- loop, erofs, dm-verity, binder must be built-in (`=y`) — first-stage init has no modules.
- The DTB used on the ESP is NOT the raw kernel DTB: it carries injected
  `firmware/android/fstab` nodes (see device repo AGENTS.md). Don't overwrite it
  with a stock build artifact.
