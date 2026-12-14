# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-12-14

### Changed
- **Breaking:** now a pure Dart package; the unused native code and platform channel are gone
- **Breaking:** requires `firebase_core` 3+, `firebase_messaging` 15+, `flutter_local_notifications` 20+ and Flutter 3.32+
- The example app is built on `FcmSetupService`

### Removed
- Unused `provider` dependency (add it to your app if you use it)

## [1.1.0] - 2026-12-14

### Added
- `FcmSetupService.handleBackgroundMessage`: background messages now appear in the list
- `NotificationManager.reload()`, also run on app resume and pull-to-refresh
- `requestPermission` option (default `true`), so Android 13+ gets asked

### Changed
- Silent data messages (no title, no body) are no longer listed or shown
- Minimum Flutter is 3.13

### Fixed
- Duplicate banner on iOS for foreground messages
- Notification images never rendered on Android
- Calling `initialize` twice duplicated listeners

## [1.0.1] - 2026-12-14

### Fixed
- A message arriving while storage was still loading overwrote the history
- One corrupt stored entry wiped the whole history
- Lowering `maxNotifications` did not trim the stored list
- `NotificationScreen` ignored the manager's config
- Data-only messages showed the raw payload as their body

## [1.0.0] - 2024-12-02

### Added
- Initial release of Flutter FCM Notifications plugin
- Beautiful iOS-inspired notification UI
- NotificationManager with ChangeNotifier for state management
- Persistent notification storage with SharedPreferences
- Automatic read/unread status tracking
- Date-grouped notifications (Today, Yesterday, custom dates)
- Pull-to-refresh functionality
- Filter notifications (All/Unread)
- Haptic feedback support
- NotificationConfig for full customization
- Predefined configurations (English, Indonesian, Dark theme)
- Customizable colors, text, and locale
- Empty state widget
- Notification card widget
- Support for foreground and background FCM messages
- Comprehensive documentation and examples
- Production-ready code with error handling
- Null safety support
- Clean architecture with separation of concerns

### Features
- Maximum notification limit (configurable, default 50)
- Automatic old notification cleanup
- JSON serialization for persistence
- Timestamp tracking for each notification
- Message ID tracking
- Data payload support
- Customizable animations
- Configurable haptic feedback
- Configurable pull-to-refresh
- Customizable card border radius
- Customizable empty state icon
- Support for multiple locales (Indonesian and English by default)

### Dependencies
- firebase_core: ^2.24.2
- firebase_messaging: ^14.7.10
- flutter_local_notifications: ^17.0.0
- provider: ^6.1.1
- shared_preferences: ^2.2.2
- intl: ^0.19.0

[1.0.0]: https://github.com/ulililzam/flutter_fcm_notifications/commit/467bbd3
