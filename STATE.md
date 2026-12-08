# STATE — aligned with apple-silicon-multios master plan
Updated: 2026-12-08

## Role
Android-targeted kernel delta for Apple Silicon — configs/patches over aurora-silicon/linux at the commit in kernel.pin.

## Current state
- loop driver now built-in (not module) — fixes first-stage loop-control 10s timeout
- CONFIG_CROSSBAR symbol fix landed
- golden config current

## Deployed / live
Kernel on ESP is the last built Image; loop fix NOT yet boot-confirmed (built after last test).

## Pending
- Rebuild + deploy Image; verify loop-control timeout gone in kmsg
- pin bump policy: only after boot-confirmed

## Cross-repo rules
- Interface contracts live in `apple-silicon-multios/interfaces/` — implement, don't redefine.
- Build orchestration lives in `evox-build-infra` — don't fork pipeline logic into this repo.
- Nothing is released unless pinned in `evox-m1-manifest/pins/`.
