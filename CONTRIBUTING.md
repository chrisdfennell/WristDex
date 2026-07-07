# Contributing to WristDex

Thanks for your interest in improving WristDex! This guide covers how to get
set up, build, and submit changes.

## Prerequisites

- [Garmin Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) **4.0.0+**
  (developed against **9.2.0**)
- A Connect IQ **developer key** (`developer_key.der`) — generate one from the
  VS Code Monkey C extension or the SDK tools, and place it in the project root
  (it is git-ignored and must never be committed)
- Windows with **PowerShell** (the build script targets it), or adapt the raw
  `monkeyc` commands for your platform

## Build & run

```powershell
# Compile for one device
./build.ps1 -Device fenix7

# Compile and launch in the Connect IQ simulator
./build.ps1 -Device fenix7 -Run

# Build the signed store package (.iq) for all manifest devices
./build.ps1 -Export
```

Or with the raw compiler:

```powershell
monkeyc -f monkey.jungle -o bin/WristDex.prg -y developer_key.der -d fenix7
```

## Project layout

- `source/Dex.mc` — constants, the GraphQL query, response parsing, and pure
  helpers (type colors, name prettifying, form-section index math). Anything
  that doesn't touch the UI or the network belongs here.
- `source/DexView.mc` — the three-page UI plus the in-memory cache, persistent
  storage cache, and `makeWebRequest`/`makeImageRequest` plumbing.
- `source/DexDelegate.mc` — button/touch input and the jump menu.

## Guidelines

- **Test in the simulator** on at least one round MIP device (`fenix7`) and one
  AMOLED device (`venu3`) — layouts are drawn responsively from screen
  dimensions, so both shapes matter.
- **Mind the memory budget.** Watch apps get ~1 MB on most supported devices.
  Keep API responses small (the GraphQL query fetches only what is rendered)
  and keep cache caps conservative.
- **Keep entries storage-safe.** Cached dex entries are plain arrays
  (see the `E_*` constants in `Dex.mc`) because symbol-keyed dictionaries can't
  be serialized to `Application.Storage`. If you add a field, bump the shape
  check in `Dex.isValidEntry` so stale stored entries are refetched.
- **Network changes:** PokeAPI is a free community service — don't add polling
  or bulk prefetching. One data request + one sprite request per viewed Pokémon
  is the ceiling.
- Update `CHANGELOG.md` for user-facing changes.

## Submitting

1. Fork, branch from `main`, and make your change.
2. Make sure `./build.ps1` compiles clean and the simulator run looks right.
3. Open a PR using the template, with simulator screenshots for visual changes.
