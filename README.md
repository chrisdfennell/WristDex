<h1 align="center">🔴 WristDex</h1>

<p align="center">
  <b>A Pokédex that lives on your Garmin watch.</b><br>
  Browse all 1,025 Pokémon — plus Hisuian forms and every Mega — right from your wrist.
</p>

<p align="center">
  <img src="assets/screen_overview.png" width="240" alt="WristDex showing Blaziken with type badges on a Garmin fenix 7">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-Garmin%20Connect%20IQ-007CC3">
  <img src="https://img.shields.io/badge/language-Monkey%20C-orange">
  <img src="https://img.shields.io/badge/SDK-4.0.0%2B-success">
  <img src="https://img.shields.io/badge/data-Pok%C3%A9API-EF5350">
</p>

## Features

- **Full national dex** — all 1,025 Pokémon from Kanto to Paldea
- **Legends content** — the 16 Hisuian forms (*Legends: Arceus*) and all 49 Mega
  Evolutions including the new *Legends: Z-A* megas
- **Three pages per Pokémon** — overview (sprite, types, height/weight),
  base-stat bars with color-coded values and total, and the latest English
  Pokédex flavor text
- **Live sprites** downloaded on demand and scaled for your screen
- **Offline cache** — every Pokémon you view is saved on the watch (last 200,
  LRU) and keeps working with no phone or connection
- **Jump menu** — hop to any generation, the Hisui/Mega sections, or a random
  Pokémon
- Remembers where you left off between launches

## Controls

| Input | Action |
|---|---|
| UP / DOWN (or swipe) | Previous / next Pokémon |
| SELECT (or tap) | Cycle pages: overview → stats → dex entry |
| Long-press UP (menu) | Jump to generation / Hisui forms / Megas / random |
| SELECT on an error screen | Retry the fetch |
| BACK | Exit |

## How it works

Fetching a Pokémon from PokeAPI's REST endpoint returns ~250 KB of JSON —
far too much to parse in a watch app's memory budget. WristDex instead queries
[PokeAPI's GraphQL endpoint](https://pokeapi.co/docs/graphql) (`v1beta2`) for
exactly the fields shown on screen, which brings a full entry down to about
**1 KB**. Sprites come from the [PokeAPI sprites repo](https://github.com/PokeAPI/sprites)
via Garmin's image proxy, which rescales them for the device.

On a real watch, requests route through your **paired phone's** internet
connection (Bluetooth + Garmin Connect Mobile) — no watch Wi-Fi needed.
Entries you've viewed are persisted to on-watch storage and work fully offline.

## Building

Requirements: [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/)
(4.0.0+), a developer key (`developer_key.der` in the project root — git-ignored),
and PowerShell.

```powershell
# Compile for one device
./build.ps1 -Device fenix7

# Compile and launch in the Connect IQ simulator
./build.ps1 -Device fenix7 -Run

# Build the signed store package (.iq) for all manifest devices
./build.ps1 -Export
```

Releases are built automatically by GitHub Actions when a `v*` tag is pushed —
see [.github/workflows/release.yml](.github/workflows/release.yml) for the
one-time `GARMIN_DEVELOPER_KEY` secret setup.

## Project structure

- `source/WristDexApp.mc` — app entry point
- `source/DexView.mc` — the three-page UI, caching, and networking
- `source/DexDelegate.mc` — input handling and the jump menu
- `source/Dex.mc` — constants, GraphQL query, response parsing, pure helpers
- `resources/` — strings and launcher icon
- `manifest.xml` — targets every CIQ 4.0+ watch (round and rectangular)

## Contributing

PRs welcome! See [CONTRIBUTING.md](CONTRIBUTING.md).

## Credits & legal

- Pokémon data and sprites are served by the wonderful [PokeAPI](https://pokeapi.co/).
- Pokémon and Pokémon character names are trademarks of Nintendo, Creatures Inc.,
  and GAME FREAK Inc. This is an unofficial fan project, not affiliated with,
  endorsed, or sponsored by them, and no ownership of that content is claimed.
- App code is [MIT licensed](LICENSE).
