# Flutter FCM Notifications

[![CI](https://github.com/ulililzam/flutter_fcm_notifications/actions/workflows/ci.yml/badge.svg)](https://github.com/ulililzam/flutter_fcm_notifications/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-%E2%89%A5%203.32-02569B?logo=flutter)](https://flutter.dev)

A persistent notification inbox and one-call setup for Firebase Cloud Messaging (FCM) on Android and iOS. FCM delivers a push; this package keeps it, so your users can read it later.

---

<img src="doc/inbox.png" alt="Notification inbox" width="300">

## Features

- **One-call setup** — `FcmSetupService.initialize()` handles permission, the Android channel, foreground, background and cold-start messages
- **Persistent inbox** — history survives restarts, including messages received in the background
- **Ready-made UI** — date-grouped list, unread indicator, pull-to-refresh, All/Unread filter
- **No duplicate banners** — the system banner and the local notification are never both shown
- **Images** — inline in the list, and as big pictures in Android local notifications
- **Deep links** — `onNotificationTap` with the full notification
- **Theming and i18n** — Indonesian, English and dark presets; every text and color is configurable

---

## Requirements

| | Version |
|---|---|
| Flutter | 3.32+ |
| `firebase_core` | 3.x – 5.x |
| `firebase_messaging` | 15.x – 17.x |
| `flutter_local_notifications` | 20.x – 23.x |

With the latest Firebase packages the iOS deployment target must be 15.0 or higher.

Newer releases of those dependencies raise the Flutter, Android and iOS minimums. In particular `flutter_local_notifications` 23 needs `compileSdk 37` and Android Gradle Plugin 9; pin `^22.0.0` in your app if you are not there yet.

---

## Installation

The package is not on pub.dev yet, so depend on the repository:

```yaml
dependencies:
  flutter_fcm_notifications:
    git:
      url: https://github.com/ulililzam/flutter_fcm_notifications.git
  firebase_core: '>=3.0.0 <6.0.0'
  firebase_messaging: '>=15.0.0 <18.0.0'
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
2. Declare the Google services plugin in `android/settings.gradle.kts`:

```kotlin
plugins {
    id("com.google.gms.google-services") version "4.4.4" apply false
}
```

3. In `android/app/build.gradle.kts`, apply it and enable core library desugaring (required by `flutter_local_notifications`):

```kotlin
plugins {
    // ...
    id("com.google.gms.google-services")
}

android {
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

4. In `AndroidManifest.xml`, make system-displayed pushes use the high-importance channel:

```xml
<application ...>
    <meta-data
        android:name="com.google.firebase.messaging.default_notification_channel_id"
        android:value="high_importance_channel"/>
</application>
```

### 4. iOS

1. Add `GoogleService-Info.plist` to `ios/Runner/` through Xcode, so it is bundled
2. Target **Runner** → **Signing & Capabilities**: add `Push Notifications`, and `Background Modes` → `Remote notifications`
3. Upload your APNs key in Firebase Console
4. To receive taps on local notifications, add this to `application(_:didFinishLaunchingWithOptions:)` in `AppDelegate.swift`:

```swift
UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
```

---

## Quick Start

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_fcm_notifications/flutter_fcm_notifications.dart';
import 'package:provider/provider.dart'; // optional, add it to your app

// Must be a top-level function
@pragma('vm:entry-point')
Future<void> _backgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  await FcmSetupService.handleBackgroundMessage(message);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  final manager = NotificationManager(
    config: NotificationConfig.english, // or .indonesian, .dark, or custom
  );
  await FcmSetupService.initialize(
    manager,
    backgroundHandler: _backgroundHandler,
  );

  runApp(
    ChangeNotifierProvider.value(value: manager, child: const MyApp()),
  );
}
```

`onMessageOpenedApp` can fire before `runApp` on a cold start. If you navigate from it, wait for the first frame, as the [example](example/lib/main.dart) does.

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
  requestPermission: true, // false to ask at a moment of your choice
  androidIconName: '@mipmap/ic_launcher',
  channelId: 'high_importance_channel',
  channelName: 'High Importance Notifications',
  channelDescription: 'Used for important notifications.',
  onForegroundMessage: (message) { /* extra foreground callback */ },
  onMessageOpenedApp: (message) { /* user tapped notification */ },
  onNotificationResponse: (response) { /* local notification tapped */ },
);
```

| Method | Use |
|--------|-----|
| `handleBackgroundMessage(message)` | In your background handler: stores the message and shows it if the system won't |
| `showLocalNotification(message)` | Display a message yourself |

### NotificationManager

A `ChangeNotifier` that manages the notification lifecycle.

| Property | Type | Description |
|----------|------|-------------|
| `notifications` | `List<NotificationItem>` | All notifications, newest first |
| `unreadCount` | `int` | Number of unread notifications |
| `isInitialized` | `bool` | Whether the manager is ready |

| Method | Description |
|--------|-------------|
| `initialize()` | Load persisted data. Safe to call more than once. |
| `reload()` | Re-read storage (done automatically on resume) |
| `addNotification(RemoteMessage)` | Store a new notification from FCM |
| `markAsRead(String messageId)` | Mark one notification as read |
| `markAllAsRead()` | Mark all notifications as read |
| `removeNotification(String messageId)` | Delete a specific notification |
| `clearAll()` | Delete all notifications |

### NotificationItem

Immutable model auto-created from `RemoteMessage`.

| Field | Type | Source |
|-------|------|--------|
| `title` | `String` | `notification.title` or `data['title']` |
| `body` | `String` | `notification.body` or `data['body']` |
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

## Advanced: Manual Setup

Without `FcmSetupService`, feed the manager yourself:

```dart
FirebaseMessaging.onMessage.listen(manager.addNotification);
FirebaseMessaging.onMessageOpenedApp.listen(manager.addNotification);

final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
if (initialMessage != null) {
  await manager.addNotification(initialMessage);
}
```

Store background messages by calling `FcmSetupService.handleBackgroundMessage` from your handler.

---

## Behavior and Limitations

- Silent data messages (no `title`, no `body`) are not listed or shown.
- On iOS the background handler runs only for messages sent with `content-available: true`. Others reach the inbox only when the user taps them.
- Images appear in system notifications on iOS only if your app has a Notification Service Extension.
- History is kept in `SharedPreferences`, unencrypted. Don't send secrets in push payloads.

---

## Architecture

```
lib/
├── flutter_fcm_notifications.dart   # Public exports
└── src/
    ├── config/     # NotificationConfig
    ├── managers/   # NotificationManager: state and persistence
    ├── models/     # NotificationItem
    ├── screens/    # NotificationScreen
    ├── services/   # FcmSetupService
    └── widgets/    # Card and empty state
```

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

---

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
