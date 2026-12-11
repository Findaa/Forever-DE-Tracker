# Forever DE Tracker

**Know what to buy. Know what to disenchant.**

[![Latest release](https://img.shields.io/github/v/release/Findaa/Forever-DE-Tracker?label=release&color=gold)](https://github.com/Findaa/Forever-DE-Tracker/releases/latest)
[![Validation](https://github.com/Findaa/Forever-DE-Tracker/actions/workflows/validate.yml/badge.svg?branch=develop)](https://github.com/Findaa/Forever-DE-Tracker/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-yellow.svg)](https://opensource.org/license/mit)

A lightweight gold-making companion for **World of Warcraft: Forever**. Track enchanting material prices, calculate equipment buyout thresholds and turn your market data into disenchanting opportunities — all inside the game.

No spreadsheets. No manual calculations. No external software.

<p align="center">
  <a href="https://www.curseforge.com/wow/addons/forever-de-tracker"><strong>Download on CurseForge</strong></a> ·
  <a href="https://github.com/Findaa/Forever-DE-Tracker/releases">GitHub Releases</a> ·
  <a href="https://github.com/Findaa/Forever-DE-Tracker/issues">Report an issue</a>
</p>

## Live market dashboard

<p align="center">
  <img src="assets/fde1.webp" alt="Forever DE v1.1.1 market dashboard showing live reagent prices, scan progress and disenchanting buyout thresholds" width="650">
</p>

| Market tracking | Disenchanting calculator |
| --- | --- |
| Live reagent prices while scanning | Separate armor and weapon thresholds |
| Lowest observed unit buyout | Required levels 46–50, 51–55 and 56–60 |
| Animated loading and scan progress | Adjustable profit buffer (0–50%) |
| Individual retries for failed queries | 5% Auction House fee included |
| Price age and stale-data warnings | Automatic recalculation |

The compact dashboard uses native WoW item icons, adjustable zoom, movable positioning and persistent settings.

> **Important:** Disenchanting formulas assume the use of [Arcane Salvager (Wowhead)](https://www.wowhead.com/forever/item=279985/arcane-salvager).

## ForeverForge Auction integration

**Turn calculated buyout thresholds into sniper targets without entering prices manually.**

Forever DE optionally integrates with [ForeverForge Auction](https://www.curseforge.com/wow/addons/foreverforge-auction). The dedicated **ForeverForge Snipe Fill** tab lets you preview, create and update sniper targets using your current market data and profit buffer.

<p align="center">
  <img src="assets/fde2.webp" alt="ForeverForge Snipe Fill tab showing equipment thresholds, target budgets, experimental armor option and synchronization controls" width="650">
</p>

- Generate up to six targets for uncommon armor and weapons.
- Populate required-level ranges, maximum buyout and confirmation prices automatically.
- Set a spending cap per target and preview the combined caps.
- Update managed targets without duplicating them or replacing manual rules.
- Include experimental level 56–60 armor if desired.
- Block synchronization when required prices are stale, missing or incomplete, or when detected sniper activity is ongoing.

### How to synchronize

1. Install a compatible version of ForeverForge Auction (the current adapter supports **2.16.2**).
2. Scan all six materials in Forever DE and stop the market scan.
3. Stop the ForeverForge sniper and open **ForeverForge Snipe Fill**.
4. Review the prices, set your budget per target and choose whether to include experimental armor.
5. Click **Create / update targets**.
6. Open ForeverForge Auction → Sniper → Targets. Review and manually enable the generated rules.

Generated targets are disabled by default, including after synchronization. Forever DE never starts sniper sessions or purchases items itself. Each target has its own spending cap; the combined caps are not a shared spending limit.

**ForeverForge is not required.** The integration tab is hidden when a compatible installation is not detected. The market dashboard remains fully standalone. ForeverForge is a separate addon and is not included in this repository or release packages.

## Getting started

1. Download Forever DE from [CurseForge](https://www.curseforge.com/wow/addons/forever-de-tracker) or [GitHub Releases](https://github.com/Findaa/Forever-DE-Tracker/releases).
2. Extract the `ForeverDE` folder into your game's `Interface/AddOns` directory.
3. Restart WoW or type `/reload`.
4. Open the Auction House, type `/fde` and click **Start**.

Use the buffer controls to reduce the recommended buyout prices, and the zoom controls to adjust the window size.

### Tracked materials

| Dust | Essences | Shards |
| --- | --- | --- |
| Dream Dust | Lesser Eternal Essence | Small Brilliant Shard |
| Illusion Dust | Greater Eternal Essence | Large Brilliant Shard |

### Slash commands

| Command | Action |
| --- | --- |
| `/fde` | Show or hide the dashboard |
| `/fde start` | Start market scanning |
| `/fde stop` | Stop market scanning |
| `/fde debug` | Display diagnostic information |

## Understanding the numbers

The maximum buyout represents an estimated break-even purchase price after the Auction House fee, reduced by your chosen profit buffer. Disenchanting is probabilistic: individual yields may vary and listed reagent prices do not guarantee successful sales.

Incomplete auction results are marked in orange with `~`. Stale or unavailable prices cannot be used for synchronization. The level 56–60 armor formula remains experimental.

## Privacy & performance

Forever DE runs entirely inside the WoW client using native game APIs. Settings and cached prices are stored locally. No credentials, external connections, telemetry or desktop companion are required. The addon respects Auction House query throttling and does not automate purchases, bids, sales or disenchanting.

## Development

<details>
<summary>Architecture, testing and release workflow</summary>

### Architecture

| Module | Responsibility |
| --- | --- |
| `Config.lua` | Reagents, formulas and shared constants |
| `Model.lua` | Calculations, currency formatting and saved settings |
| `Auction.lua` | Native Auction House API adapter |
| `Scanner.lua` | Query scheduling, state transitions and retries |
| `ForeverForge.lua` | Optional integration adapter and target synchronization |
| `SniperView.lua` | Integration-specific interface |
| `UI.lua` | Dashboard rendering and controls |
| `ForeverDE.lua` | Application lifecycle and slash commands |

Modules communicate through WoW's private addon namespace. There are no additional runtime libraries. The optional ForeverForge adapter uses version-checked integration interfaces, including internal interfaces that may change in future ForeverForge releases.

### Testing

From the repository root, using Lua 5.1:

```sh
bash scripts/validate.sh
```

Automated tests use mocked game APIs. Changes should also be tested in-game.

### Releases

- `develop` — ongoing development.
- `master` — stable releases.
- `release/X.Y.Z` — immutable release tags.

Update the TOC version and `CHANGELOG.md`, merge into `master` through a pull request, then create and push an annotated release tag. For example, for a future 1.1.2 release:

```sh
git switch master
git pull --ff-only origin master
git tag -a release/1.1.2 -m "Forever DE 1.1.2"
git push origin release/1.1.2
```

The configured release pipeline validates the addon, packages the installable ZIP, creates a GitHub release and submits the package to CurseForge. Monitor publishing in GitHub Actions.

</details>

## Feedback & contributions

Found a bug or have an idea for a new feature? Open an [issue on GitHub](https://github.com/Findaa/Forever-DE-Tracker/issues). See [CHANGELOG.md](CHANGELOG.md) for release history.

## License

Forever DE Tracker is licensed under the [MIT License](https://opensource.org/license/mit).

Copyright © 2026 Findaa.

---

*Forever DE is an independent community addon and is not affiliated with Blizzard Entertainment or the ForeverForge developers.*
