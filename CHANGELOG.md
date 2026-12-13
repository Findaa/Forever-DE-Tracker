# Changelog

## 1.2.3

- Remove the permanent equipment-filter hint; show a five-second confirmation in the section header when filters change during an active Sniper session.

- Allow mouse-wheel up or down anywhere over the addon window while the Sniper tab is visible to submit one player-initiated purchase when an opportunity is ready; retain click purchasing.

- Align Sniper limits and equipment filters with the dashboard palette; add collapsible sections and consistent square checkboxes; emphasize Start, Stop and Buy controls.

- Keep Sniper sessions running when item metadata or auction results are temporarily unavailable; skip unreadable listings and retry interrupted searches.
- Separate market profitability from available bag gold and session budget. Validate the actual auction buyout before displaying or purchasing an opportunity.
- Add six persistent equipment-tier checkboxes in Sniper, with independent armor and weapon selection for required levels 46–50, 51–55 and 56–60.
- Apply equipment filters immediately without ending the active session; prevent purchases from disabled tiers.
- Show separate bag gold and session budget rejection counts.

## 1.2.2

- Continue sniping after unconfirmed purchase requests; reserve their costs and review them individually after the session ends.
- Persist unresolved requests per session, match late confirmations by auction ID, and prevent repeat submissions.

## 1.2.1

- Keep the active session and its remaining budget while reviewing an uncertain purchase; resume automatically after reconciliation. Add direct navigation from Sniper to purchase review.

- Clarify pending purchases in Sniper and Session, display the item and cost, show a countdown before manual review, and explain how to record or clear a purchase.

- Allow direct entry of the profit buffer (whole percentages from 0 to 50), with mouse-wheel adjustment and existing plus/minus controls.
- Reject invalid entries, preserve the last valid buffer, and clear the displayed sniper opportunity when the buffer changes.

## 1.2.0

- Move navigation to the top: Market, Sniper, Session and optional Export.
- Add native equipment browse and single-item search with manual purchase confirmation.
- Add session budgets, confirmed purchase records, expected returns and ROI.
- Automatically start and end buying sessions with the native Sniper. Merge adjacent completed sessions from history.
- Automatically pause equipment searches for a single reagent refresh cycle at a configurable interval (default two minutes), then resume the same session.
- Reuse the Market status panel styling in Sniper, with a reagent refresh progress bar.
- Move session budget and refresh settings into Sniper, display the refresh countdown, and disable conflicting controls during scans.
- Preserve the existing optional ForeverForge export.
- Improve native sniper browse handling, cached search refresh and scan diagnostics.
- Fix rejection of grouped non-stackable equipment listings; use sample links when available.
- Shorten the native query interval to 750ms while retaining AH throttling, rank browse candidates and report rejection reasons and timing.
- Add a manual Refresh control with mouse-wheel support; include experimental 56–60 armor with a warning.
- Keep native Sniper independent of optional ForeverForge; explain pending purchases and allow manual reconciliation from Session.
- Development candidate: in-game API and layout testing pending.

## 1.1.1

- Refined native UI colors, hover states, active tabs and tab-specific window height. No new assets.
- Positioned scan controls below the status bar and grouped buffer and zoom controls in one row.

## 1.1.0

- Added optional ForeverForge Snipe Fill tab for ForeverForge Auction 2.16.2.
- Explicitly synchronize disabled fixed-price targets using fresh complete reagent prices.
- Preserve manual targets and enforce target capacity.
- Stop Forever DE scanning while ForeverForge sniper or purchase activity is detected.
- Experimental armor rules remain opt-in.
- Show the number of saved managed targets, available capacity, and actionable price validation messages.

## 1.0.3

- Encapsulated scanner presentation state and simplified scan modes.
- Removed positional formula grouping and duplicate version metadata.
- Mark incomplete auction results and dependent estimates as provisional.
- Consolidated CI validation and added author metadata.
- Expanded regression coverage.

## 1.0.2

- Split the monolithic addon into configuration, model, auction adapter, scanner, UI and entry point.
- Preserved formulas, query arguments, layout and saved-variable format.
- Added mocked scanner and calculation regression tests.
- Preserve last known price after unsuccessful scans; block dependent estimates on failed data.
- Continue scanning after individual query or result errors.
- Added validation and tag-triggered release workflows.

## 1.0.1

- Added loading animations, scan progress and per-reagent retry controls.
