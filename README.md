# Flutter FCM Notifications

[![Pub Version](https://img.shields.io/pub/v/flutter_fcm_notifications)](https://pub.dev/packages/flutter_fcm_notifications)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)
[![Flutter](https://img.shields.io/badge/Flutter-%E2%89%A5%203.0.0-02569B?logo=flutter)](https://flutter.dev)

A production-ready Flutter plugin for Firebase Cloud Messaging (FCM) with persistent storage, a beautiful iOS-inspired notification UI, and a single-call setup for Android and iOS.

---

## Features

- **One-call setup** — `FcmSetupService.initialize()` wires up local notifications, iOS foreground options, background handler, foreground listener, and cold-start messages in one shot
- **Persistent storage** — notifications survive app restarts via SharedPreferences
- **iOS-inspired UI** — date-grouped list, unread indicator dot, pull-to-refresh, All/Unread filter
- **Image support** — renders notification images inline
- **Deep link / click action** — `onNotificationTap` callback with full notification context
- **Full FCM payload** — extracts `imageUrl`, `clickAction`, `channelId`, `tag`, `color` automatically
- **Theming & i18n** — built-in Indonesian, English, and Dark presets; all text and colors customizable
- **30+ configurable properties** — tune every visual and behavioral aspect
- **ChangeNotifier-based** — works seamlessly with Provider, Consumer, or any listener pattern

---

## Platform Support

| Platform | Minimum Version |
|----------|----------------|
| Flutter  | 3.0.0          |
| Dart     | 3.0.0          |
| Android  | SDK 21 (5.0)   |
| iOS      | 12.0           |

---

## Installation

Add to your `pubspec.yaml`:

```yaml
dependencies:
  flutter_fcm_notifications: ^1.0.0

  # Peer dependencies
  firebase_core: ^2.24.2
  firebase_messaging: ^14.7.10
  provider: ^6.1.1
```

```bash
flutter pub get
```

---

## Firebase Project Setup

### 1. Create a Firebase Project

1. Open [Firebase Console](https://console.firebase.google.com)
2. Create or select a project
3. Register your Android and/or iOS app

### 2. Generate `firebase_options.dart`

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

### 3. Android

1. Place `google-services.json` in `android/app/`
2. Root `android/build.gradle.kts`:

```kotlin
plugins {
    id("com.google.gms.google-services") version "4.4.4" apply false
}
```

3. App `android/app/build.gradle.kts`:

```kotlin
plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}
```

4. `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>

<application ...>
    <meta-data
        android:name="com.google.firebase.messaging.default_notification_channel_id"
        android:value="high_importance_channel"/>
</application>
```

### 4. iOS

1. Place `GoogleService-Info.plist` in `ios/Runner/` (drag into Xcode so it's bundled correctly)
2. In Xcode, select target **Runner** → **Signing & Capabilities** → add:
   - `Push Notifications`
   - `Background Modes` → check `Remote notifications`

---

## Quick Start

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_fcm_notifications/flutter_fcm_notifications.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';

// Must be a top-level function
@pragma('vm:entry-point')
Future<void> _backgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FcmSetupService.showLocalNotification(message);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final manager = NotificationManager(
    config: NotificationConfig.english, // or .indonesian, .dark, or custom
  );
  await manager.initialize();

  await FcmSetupService.initialize(
    manager,
    backgroundHandler: _backgroundHandler,
  );

  runApp(
    ChangeNotifierProvider.value(
      value: manager,
      child: const MyApp(),
    ),
  );
}
```

### Notification Bell with Badge

```dart
Consumer<NotificationManager>(
  builder: (context, manager, _) {
    return Stack(
      children: [
        IconButton(
          icon: const Icon(Icons.notifications),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NotificationScreen(manager: manager),
            ),
          ),
        ),
        if (manager.unreadCount > 0)
          Positioned(
            right: 8, top: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.red, shape: BoxShape.circle,
              ),
              child: Text(
                '${manager.unreadCount}',
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ),
      ],
    );
  },
)
```

---

## API Reference

### FcmSetupService

The recommended way to set up the entire FCM stack in one call.

```dart
await FcmSetupService.initialize(
  manager,
  backgroundHandler: _backgroundHandler,
  androidIconName: '@mipmap/ic_launcher',
  channelId: 'high_importance_channel',
  channelName: 'High Importance Notifications',
  channelDescription: 'Used for important notifications.',
  onForegroundMessage: (message) { /* extra foreground callback */ },
  onMessageOpenedApp: (message) { /* user tapped notification */ },
  onNotificationResponse: (response) { /* local notification tapped */ },
);
```

Show a local notification manually (useful inside background handlers):

```dart
await FcmSetupService.showLocalNotification(message);
```

### NotificationManager

A `ChangeNotifier` that manages the notification lifecycle.

| Property | Type | Description |
|----------|------|-------------|
| `notifications` | `List<NotificationItem>` | All notifications, newest first |
| `unreadCount` | `int` | Number of unread notifications |
| `isInitialized` | `bool` | Whether the manager is ready |

| Method | Description |
|--------|-------------|
| `initialize()` | Load persisted data. Call once before use. |
| `addNotification(RemoteMessage)` | Store a new notification from FCM |
| `markAsRead(String messageId)` | Mark one notification as read |
| `markAllAsRead()` | Mark all notifications as read |
| `removeNotification(String messageId)` | Delete a specific notification |
| `clearAll()` | Delete all notifications |

### NotificationItem

Immutable model auto-created from `RemoteMessage`.

| Field | Type | Source |
|-------|------|--------|
| `title` | `String` | `notification.title` |
| `body` | `String` | `notification.body` |
| `timestamp` | `DateTime` | Time received |
| `messageId` | `String` | Firebase ID or UUID fallback |
| `isRead` | `bool` | Read status |
| `data` | `Map?` | Full data payload |
| `imageUrl` | `String?` | `android.imageUrl` or `data['image']` |
| `clickAction` | `String?` | `data['click_action']` |
| `channelId` | `String?` | `android.channelId` |
| `tag` | `String?` | `android.tag` |
| `color` | `String?` | `android.color` (hex) |

---

## Customization

### Presets

```dart
NotificationConfig.english      // English, light
NotificationConfig.indonesian   // Indonesian, light
NotificationConfig.dark         // Dark theme
```

### Custom Config

```dart
final config = NotificationConfig(
  primaryColor: const Color(0xFF007AFF),
  backgroundColor: const Color(0xFFF2F2F7),
  locale: 'en_US',
  maxNotifications: 100,
  appBarTitle: 'Notifications',
  enableHapticFeedback: true,
  enablePullToRefresh: true,
  cardBorderRadius: 12.0,
  onNotificationTap: (notification) {
    final route = notification.clickAction ?? '/notifications';
    context.go(route);
  },
);

NotificationScreen(manager: manager, config: config);
```

### Mix Presets with Overrides

```dart
NotificationConfig.dark.copyWith(
  primaryColor: Colors.purple,
  locale: 'en_US',
  onNotificationTap: (n) => context.go(n.clickAction ?? '/'),
)
```

<details>
<summary>All configurable properties</summary>

| Property | Type | Default |
|----------|------|---------|
| `primaryColor` | `Color` | `0xFF007AFF` |
| `backgroundColor` | `Color` | `0xFFF2F2F7` |
| `cardBackgroundColor` | `Color` | `Colors.white` |
| `unreadCardBackgroundColor` | `Color` | `0xFFF8F8F8` |
| `titleTextColor` | `Color` | `Colors.black` |
| `bodyTextColor` | `Color` | `0xFF6B6B70` |
| `secondaryTextColor` | `Color` | `0xFF8E8E93` |
| `unreadIndicatorColor` | `Color` | `0xFF007AFF` |
| `dateHeaderColor` | `Color` | `0xFF8E8E93` |
| `locale` | `String` | `'id_ID'` |
| `maxNotifications` | `int` | `50` |
| `appBarTitle` | `String` | `'Notifikasi'` |
| `markAllReadText` | `String` | `'Tandai Sudah Dibaca'` |
| `allNotificationsText` | `String` | `'Semua Notifikasi'` |
| `unreadFilterText` | `String` | `'Belum Dibaca'` |
| `noNotificationsTitle` | `String` | `'Tidak Ada Notifikasi'` |
| `noNotificationsSubtitle` | `String` | `'Notifikasi baru...'` |
| `todayLabel` | `String` | `'Hari ini'` |
| `yesterdayLabel` | `String` | `'Kemarin'` |
| `enableHapticFeedback` | `bool` | `true` |
| `enablePullToRefresh` | `bool` | `true` |
| `cardBorderRadius` | `double` | `12.0` |
| `emptyStateIcon` | `IconData` | `Icons.notifications_active` |
| `emptyStateIconSize` | `double` | `40.0` |
| `onNotificationTap` | `Function?` | `null` |

</details>

---

## Deep Linking

`onNotificationTap` is called after the notification is automatically marked as read.

```dart
// GoRouter
NotificationConfig(
  onNotificationTap: (notification) {
    context.go(notification.clickAction ?? '/notifications');
  },
)

// Custom logic from data payload
NotificationConfig(
  onNotificationTap: (notification) {
    final orderId = notification.data?['order_id'];
    if (orderId != null) {
      context.go('/orders/$orderId');
    }
  },
)
```

---

## Sending Notifications

### Firebase Console

1. Firebase Console → Cloud Messaging → Send your first message
2. Fill in title and body
3. Target your app → Send test message with your device's FCM token

### Backend (Node.js + Firebase Admin SDK)

```javascript
const admin = require('firebase-admin');

await admin.messaging().send({
  token: 'DEVICE_FCM_TOKEN',
  notification: {
    title: 'Order Confirmed',
    body: 'Your order #1234 is being processed.',
    imageUrl: 'https://example.com/promo.jpg',
  },
  data: {
    click_action: '/orders/1234',
    order_id: '1234',
  },
  android: {
    notification: {
      channelId: 'high_importance_channel',
      priority: 'high',
    },
  },
  apns: {
    payload: { aps: { sound: 'default' } },
  },
});
```

---

## Advanced: Manual Setup (without FcmSetupService)

If you need full control over the FCM lifecycle:

```dart
FirebaseMessaging.onMessage.listen((message) {
  manager.addNotification(message);
});

FirebaseMessaging.onMessageOpenedApp.listen((message) {
  manager.addNotification(message);
});

final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
if (initialMessage != null) {
  await manager.addNotification(initialMessage);
}

FirebaseMessaging.onBackgroundMessage(_backgroundHandler);
```

---

## Architecture

```
lib/
├── flutter_fcm_notifications.dart        # Barrel export
└── src/
    ├── config/
    │   └── notification_config.dart      # 30+ customizable properties
    ├── managers/
    │   └── notification_manager.dart     # ChangeNotifier + persistence
    ├── models/
    │   └── notification_item.dart        # Immutable model + JSON serialization
    ├── screens/
    │   └── notification_screen.dart      # Full notification list UI
    ├── services/
    │   └── fcm_setup_service.dart        # One-call FCM + local notifications
    └── widgets/
        ├── notification_card.dart        # Card with image support
        └── empty_state_widget.dart       # Empty state
```

---

## Contributing

Contributions are welcome. Please open an issue first to discuss what you'd like to change.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/my-feature`)
3. Commit your changes (`git commit -m 'Add my feature'`)
4. Push to the branch (`git push origin feature/my-feature`)
5. Open a Pull Request

---

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
