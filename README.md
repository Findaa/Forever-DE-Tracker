# Forever DE Tracker

**Know what to buy. Know what to disenchant.**

Forever DE is a lightweight disenchanting profitability tracker for World of Warcraft: Forever. It tracks Auction House reagent prices and calculates the maximum profitable purchase price for uncommon armor and weapons. No external software, accounts or subscriptions required.

## Features

Live reagent prices while scanning, six required-level profitability estimates, adjustable profit buffer, loading indicators, retries, stale price detection, and a movable scalable interface. The 5% Auction House fee is included. Estimates are statistical, not guaranteed profit; the 56–60 armor formula is provisional.

## Installation

Copy the `ForeverDE` directory into your game's `Interface/AddOns` directory. Restart or `/reload`, open the Auction House and press Start.

Commands: `/fde` toggles the window, `/fde start` starts scanning, `/fde stop` stops it, and `/fde debug` prints diagnostics.

## Architecture

- `Config.lua`: item IDs, formulas, timings and release version.
- `Model.lua`: saved settings, price validation, currency and pure calculation functions.
- `Auction.lua`: native Auction House API adapter.
- `Scanner.lua`: query scheduling, state transitions, retry and timeout handling.
- `UI.lua`: frame construction, rendering and controls.
- `ForeverDE.lua`: lifecycle events, ticker and slash commands.

The WoW private addon namespace connects modules. SavedVariables retain their existing schema. No runtime libraries, HTTP calls, telemetry or automatic purchases.

## Development

Run `lua5.1 tests/run.lua` from the repository root. Tests use a mock Auction House API and do not require WoW. Validate syntax with `luac5.1 -p` on each Lua file. In-game tests are still required.

Use `develop` for development and `master` for stable releases. Update the version in the TOC and Config.lua and add a changelog entry. Merge into master via PR, then create an annotated `release/X.Y.Z` tag on master and push the tag. Actions validate and package the addon and create a GitHub release. Upload the generated ZIP to CurseForge manually.

## Privacy

Prices and settings remain in local WoW SavedVariables. No credentials or external connections.

Report bugs at https://github.com/Findaa/Forever-DE-Tracker/issues.

Independent community addon; not affiliated with Blizzard Entertainment.
