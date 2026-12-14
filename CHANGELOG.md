# Changelog

All notable changes to this project will be documented in this file.

## [1.3.6] - 2026-03-08

### Added
- Added an overlay configuration tab with persistent voice-circle options and diagnostics logging.
- Added configurable overlay hotkeys for lock/unlock and find/move overlay actions.
- Added OSD notification feedback for overlay lock/unlock when triggered via hotkey.

### Changed
- Overlay lock/unlock and find hotkeys can now be disabled by leaving them empty.
- Updated overlay usage docs in README (F11 find/move and custom/disable hotkeys).

### Fixed
- Fixed overlay tab layout regressions after recent overlay UI changes.
- Fixed overlay "Find Overlay" callback mismatch in UI script.
- Improved overlay positioning fallback behavior and logging.
