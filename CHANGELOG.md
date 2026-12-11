# Changelog

## 1.0.2

- Split the monolithic addon into configuration, model, auction adapter, scanner, UI and entry point.
- Preserved formulas, query arguments, layout and saved-variable format.
- Added mocked scanner and calculation regression tests.
- Preserve last known price after unsuccessful scans; block dependent estimates on failed data.
- Continue scanning after individual query or result errors.
- Added validation and tag-triggered release workflows.

## 1.0.1

- Added loading animations, scan progress and per-reagent retry controls.
