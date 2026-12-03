# Hardware install — J313 (M1 MacBook Air)

Physical procedure. Every step here happens on the target Mac, most of
them with fingers on the power button. Nothing here is automatable from
the build machine — Apple boot policy requires physical-presence
enrollment by design.

## What exists already (verified artifacts)

```
esp/
├── stage2.bin            4.3 MB   aura+dtbs+u-boot composite, SHA-256 receipted
├── Image                  62 MB   kernel cafee219 (erofs/ext4/dm-init builtin)
├── j313.dtb               97 KB   same-build device tree
├── initramfs-minimal.img  1 MB    busybox smoke-test ramdisk
├── initramfs.img          1.5 MB  Android first-stage ramdisk + fstab.m1
└── extlinux/extlinux.conf         two entries: android-smoke (default), android

dist/
├── system.img   3.0 GB sparse erofs    convert: simg2img before writing
├── vendor.img    41 MB sparse erofs
├── userdata.img       tiny ext4        (first boot formats it anyway)
└── ramdisk.img                        (already packed into esp/initramfs.img)
```

## Storage layout target (per original design, external-first)

| GPT partition name | size | fs | notes |
|---|---|---|---|
| (EFI-type ESP) | >=256 MB | FAT32 | contents of esp/ above |
| system | 4 GB | erofs | raw system.img, GPT name must be exactly `system` |
| vendor | 512 MB | erofs | raw vendor.img, GPT name exactly `vendor` |
| userdata | rest | ext4 | GPT name `userdata`; first boot formats |
| metadata | 16 MB | ext4 | GPT name `metadata`; first stage mounts/formats |

The GPT names are load-bearing: fstab.m1 references /dev/block/by-name/*
which resolves GPT partition names, not types.

## The three physical phases

1. **Enroll the boot object** (once per machine+macOS update):
   aura-boot.macho is installed through the asahi-family flow — boot
   macOS recoveryOS (hold power at boot), reduced security + custom
   kernel object enrollment via kmutil. Reference implementation:
   aurora-silicon/aurora-installer (Swift engine — its partitioning and
   Recovery setup logic is the reference even though it targets Linux
   distributions, not Android). The aura-proxy ESP toggle enables RAM
   chainloading afterward so kernel iterations don't re-enroll.

2. **Smoke boot** (`android-smoke`, the default entry):
   busybox shell on the framebuffer console proves kernel, dtb, DCP
   display, NVMe, SPI input. Zero Android dependencies — always first.

3. **Android boot** (`android` entry):
   first-stage init reads fstab.m1 from the ramdisk, mounts erofs
   system+vendor read-only, formats userdata on first boot, and hands
   to second-stage init. Expect HAL-less userspace — display/input/etc
   are bring-up work. Logcat via serial or ramoops if userspace dies.

## Known-unverified points (honest list)

- U-Boot extlinux APPEND line length limits with the full cmdline
- 62 MB uncompressed Image load time/behavior in this U-Boot build —
  booti has no decompression to do, but load-address sizing is untested
- erofs first-stage mount: kernel erofs is builtin, fstab is correct,
  but nobody has mounted these images on hardware
- whether first-stage-init wants `androidboot.force_normal_boot` or
  additional params on a non-A/B, non-dynamic-partition layout
