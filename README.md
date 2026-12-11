# Forever DE Tracker

**Know what to buy. Know what to disenchant.**

A lightweight Auction House companion for **World of Warcraft: Forever** that turns live enchanting material prices into practical disenchanting buyout thresholds.

[![Latest release](https://img.shields.io/github/v/release/Findaa/Forever-DE-Tracker?label=release&color=gold)](https://github.com/Findaa/Forever-DE-Tracker/releases/latest)
[![Validation](https://github.com/Findaa/Forever-DE-Tracker/actions/workflows/validate.yml/badge.svg?branch=develop)](https://github.com/Findaa/Forever-DE-Tracker/actions/workflows/validate.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

<p align="center">
  <img src="assets/fde1.webp" alt="Forever DE in-game dashboard showing reagent prices and maximum buyout thresholds" width="650">
</p>

<p align="center">
  <a href="https://github.com/Findaa/Forever-DE-Tracker/releases">Download</a> ·
  <a href="#installation">Installation</a> ·
  <a href="https://github.com/Findaa/Forever-DE-Tracker/issues">Report an issue</a>
</p>

## Why Forever DE?

Stop guessing which items are worth disenchanting. Forever DE tracks reagent prices while you scan the Auction House and calculates how much you can afford to spend on uncommon armor and weapons, accounting for expected disenchanting yields, Auction House fees and your chosen profit buffer.

Everything runs inside WoW. No desktop companion, external software, accounts or subscriptions required.

## Features

| Market tracking | Disenchanting calculator |
| --- | --- |
| Live reagent prices while scanning | Separate armor and weapon thresholds |
| Lowest observed unit buyout | Required levels 46–50, 51–55 and 56–60 |
| Scan progress and loading animations | Adjustable profit buffer |
| Individual retries for failed queries | 5% Auction House fee included |
| Price age and stale-data warnings | Automatic recalculation |

The dashboard is movable and scalable, with persistent settings and cached prices.

## Installation

1. Download the latest addon ZIP from [GitHub Releases](https://github.com/Findaa/Forever-DE-Tracker/releases) or CurseForge.
2. Extract the `ForeverDE` folder into your game's `Interface/AddOns` directory.
3. Restart WoW or type `/reload`.
4. Open the Auction House and click **Start**.

## Usage

| Command | Action |
| --- | --- |
| `/fde` | Toggle the dashboard |
| `/fde start` | Start market scanning |
| `/fde stop` | Stop market scanning |
| `/fde debug` | Print diagnostic information |

Use the **− / +** controls to adjust the profit buffer and **A− / A+** to adjust the dashboard scale.

### Tracked materials

| Dust | Essence | Shards |
| --- | --- | --- |
| Dream Dust | Lesser Eternal Essence | Small Brilliant Shard |
| Illusion Dust | Greater Eternal Essence | Large Brilliant Shard |

### Understanding the numbers

The maximum buyout represents an estimated break-even purchase price after the Auction House fee, reduced by your selected profit buffer.

Disenchanting is probabilistic: individual results may vary, and listed prices do not guarantee sales. Partial search results are marked in orange with `~`, indicating an estimate based on observed listings rather than a confirmed market minimum. The level 56–60 armor formula remains provisional.

## Development

<details>
<summary>Architecture, testing and release workflow</summary>

### Architecture

The addon uses native Lua and WoW APIs, without third-party runtime libraries.

| Module | Responsibility |
| --- | --- |
| `Config.lua` | Reagents, formulas and shared constants |
| `Model.lua` | Calculations, currency formatting and saved settings |
| `Auction.lua` | Native Auction House API adapter |
| `Scanner.lua` | Query scheduling, state transitions and retries |
| `UI.lua` | Frame construction, rendering and controls |
| `ForeverDE.lua` | Application lifecycle and slash commands |

Modules communicate through WoW's private addon namespace.

### Testing

From the repository root, using Lua 5.1:

```sh
lua5.1 tests/run.lua
bash scripts/validate.sh
```

The tests use mocked Auction House APIs. Changes must also be tested in-game.

### Releases

- `develop` — ongoing development.
- `master` — stable releases.
- `release/X.Y.Z` — immutable release tags.

Update the TOC version and changelog, merge into `master` through a pull request, then create and push an annotated release tag.

```sh
git tag -a release/1.0.4 -m "Forever DE 1.0.4"
git push origin release/1.0.4
```

The release workflow validates the addon, packages the installable ZIP and creates a GitHub release. The resulting ZIP can be uploaded to CurseForge manually.

</details>

## Privacy

Forever DE runs entirely within the game client. Prices and settings are stored locally through WoW SavedVariables. No credentials, external connections, telemetry or automatic purchases are required.

## Feedback

Found a bug or have an idea? Open an [issue on GitHub](https://github.com/Findaa/Forever-DE-Tracker/issues).

---

*Forever DE is an independent community addon and is not affiliated with Blizzard Entertainment.*

