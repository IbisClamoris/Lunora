# Changelog

All notable user-facing changes to Lunora are recorded here.

## [1.0.22] - 2026-12-04

### Improved
- Improved touch accessibility of shared section actions on Android with a 48 dp minimum target while preserving the desktop layout.
- Integrated the latest shared UI and release-pipeline updates from the main branch.
- Prepared a unified Windows x64 and Android ARM64 release build with SHA-256 checksums.

## [1.0.12] - 2026-12-01

### Added
- Added Android system-scheduled reminders that can be delivered while Lunora is not running.
- Added Android notification permission handling and scheduled-notification restoration after device reboot.
- Combined the Windows x64 installer and Android ARM64 APK into one stable release pipeline.
- Added SHA-256 checksum files for both platform installers.

### Fixed
- Started the Android notification service after loading application settings.
- Cancelled system-scheduled Android alarms when their source reminders are removed.
- Aligned the timezone package version with flutter_local_notifications 22.

### Improved
- Updated the README and release guide for the cross-platform release process.
- Kept the existing local reminder database and Windows notification behavior.

## [1.0.11] - 2026-12-01

### Added
- Added the Android backup management entry to Settings.

## [1.0.10] - 2026-12-01

### Fixed
- Fixed SHA-256 checksum parsing in the Android in-app updater.

## [1.0.9] - 2026-12-01

### Added
- Added Android backup import and export.

## [1.0.8] - 2026-11-30

### Added
- Established the Android release baseline and permanent app signing.

## [1.0.7] - 2026-11-26

### Added
- Added configurable dashboard widget placement with independent column and ordering controls.
- Added customizable quick actions with selectable shortcuts, ordering, and visible item count.
- Added configurable smart reminder lead times for tasks and study sessions.

### Improved
- Improved dashboard layout flexibility while preserving saved placement on narrow screens.
- Rescheduled pending task and study reminders when the lead-time preference changes.
- Preserved existing notification delivery behavior and defaulted existing installations to a 15-minute reminder lead time.

## [1.0.4] - 2026-11-15

### Improved
- Completed English localization across the application, including core screens, dialogs, forms, filters, search, empty states, and feedback messages.
- Improved consistency of bilingual labels and dynamic text throughout the interface.

### Fixed
- Fixed remaining Russian text appearing when English is selected.
- Corrected localized labels and plural forms in planner, calendar, books, recipes, wishlist, finance, backup management, and web search screens.

## [1.0.2] - 2026-11-14

### Added
- Added in-app Windows update checks with explicit confirmation.
- Added SHA-256 verification and a database backup before installing an update.
- Added a branded Lunora Windows installer and generated application/tray branding assets.

### Improved
- Preserved the existing installation directory during updates.
- Added bilingual update settings and an automatic update-check preference.

## [1.0.1] - 2026-11-13

### Fixed
- Fixed a database migration failure when the legacy database was missing the `shopping_lists` parent table.
- Hardened the v25 migration preflight and preserved existing shopping item records during the schema repair.
- Added regression coverage for the missing-parent-table scenario and foreign-key integrity.

### Improved
- Improved compatibility with older database schemas during migration.
- Verified the Windows release build and installer in CI.

## [1.0.0]

- Initial stable Windows release.
