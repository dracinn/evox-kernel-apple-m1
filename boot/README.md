# Boot packaging — J313 (M1 MacBook Air, t8103)

Boot chain (verified design from the pre-migration project):

```
Apple Boot ROM / iBoot (boot policy, untouched)
  → aura-boot.macho         stage-1 chainload object (RELEASE=1 CHAINLOADING=1)
  → stage2.bin on ESP       aura + kernel DTBs + gzip U-Boot, SHA-256 receipted
  → U-Boot                  apple_m1_defconfig
  → extlinux.conf           boot menu (this directory)
  → booti Image + initramfs + j313.dtb
  → Android first-stage init
```

## ESP layout

```
/stage2.bin                  composite stage-2 (aura + dtbs + u-boot)
/extlinux/extlinux.conf      boot menu
/Image                       Android-targeted kernel (pinned build)
/j313.dtb                    t8103-j313 device tree from the same build
/initramfs-minimal.img       busybox smoke-test ramdisk
/initramfs.img               Android ramdisk (EvoX build artifact: ramdisk.img)
```

## Entries

- `android-smoke` (default): busybox initramfs — proves kernel, DTB,
  display, NVMe, input on hardware with zero Android dependencies.
  Always validate this first after any kernel/dtb change.
- `android`: full EvoX first-stage init. Requires the GPT partitions
  named in fstab.m1 (system, vendor, userdata, metadata) to exist;
  first-stage init mounts erofs system/vendor read-only.

## Invariants

- DTBs must come from the same pinned kernel build as Image — never
  reuse previously installed stage-2 or older DTs.
- `androidboot.hardware=m1` is load-bearing: fstab.m1 and ueventd.m1.rc
  resolve by it.
- Apple boot policy + the aura chain replace phone AVB in stage 1;
  Android dm-verity arrives with stage-2 dynamic partitions.
