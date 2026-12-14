import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../managers/notification_manager.dart';
import '../models/notification_item.dart';

/// A convenience service that centralises Firebase Cloud Messaging (FCM)
/// and [FlutterLocalNotificationsPlugin] initialisation for Android and iOS.
///
/// Call [FcmSetupService.initialize] once in `main()` **after** Firebase has
/// been initialised.
///
/// ## Example
/// ```dart
/// @pragma('vm:entry-point')
/// Future<void> _bgHandler(RemoteMessage message) async {
///   await Firebase.initializeApp();
///   await FcmSetupService.handleBackgroundMessage(message);
/// }
///
/// void main() async {
///   WidgetsFlutterBinding.ensureInitialized();
///   await Firebase.initializeApp();
///
///   final manager = NotificationManager();
///   await FcmSetupService.initialize(manager, backgroundHandler: _bgHandler);
///
///   runApp(MyApp());
/// }
/// ```
class FcmSetupService {
  FcmSetupService._(); // Prevent instantiation

  /// Shared [FlutterLocalNotificationsPlugin] instance.
  ///
  /// Accessible when you need to schedule or cancel notifications directly,
  /// e.g. from a custom background handler.
  static final FlutterLocalNotificationsPlugin localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static const String _defaultChannelId = 'high_importance_channel';
  static const String _defaultChannelName = 'High Importance Notifications';
  static const String _defaultChannelDescription =
      'This channel is used for important notifications.';
  static const String _defaultIcon = '@mipmap/ic_launcher';
  static const int _maxImageBytes = 5 * 1024 * 1024;

  static bool _pluginReady = false;
  static final List<StreamSubscription<RemoteMessage>> _subscriptions = [];
  static AppLifecycleListener? _lifecycleListener;

  // ─── Public API ────────────────────────────────────────────────────────────

  /// Initialises the full FCM + local-notification stack.
  ///
  /// Calling it again replaces the previous listeners instead of adding more.
  ///
  /// Parameters:
  /// - [manager] — the [NotificationManager] that stores incoming messages.
  /// - [backgroundHandler] — a **top-level** `@pragma('vm:entry-point')`
  ///   function that handles background messages, normally one that calls
  ///   [handleBackgroundMessage]. Pass `null` to skip.
  /// - [requestPermission] — ask the user for notification permission
  ///   (iOS and Android 13+). Pass `false` to ask at a moment of your choice.
  /// - [androidIconName] — drawable/mipmap resource name for the notification
  ///   icon. Defaults to `'@mipmap/ic_launcher'`.
  /// - [channelId] / [channelName] / [channelDescription] — Android channel.
  /// - [onForegroundMessage] — optional extra callback fired *after* the
  ///   manager has stored the foreground message.
  /// - [onMessageOpenedApp] — optional callback when user taps a background
  ///   notification to open the app.
  /// - [onNotificationResponse] — optional callback when user taps a local
  ///   notification (payload is the message ID).
  static Future<void> initialize(
    NotificationManager manager, {
    Future<void> Function(RemoteMessage)? backgroundHandler,
    bool requestPermission = true,
    String androidIconName = _defaultIcon,
    String channelId = _defaultChannelId,
    String channelName = _defaultChannelName,
    String channelDescription = _defaultChannelDescription,
    void Function(RemoteMessage message)? onForegroundMessage,
    void Function(RemoteMessage message)? onMessageOpenedApp,
    void Function(NotificationResponse response)? onNotificationResponse,
  }) async {
    await manager.initialize();
    await _initializePlugin(androidIconName, onNotificationResponse);

    // ── Android notification channel ──────────────────────────────────────
    await localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDescription,
            importance: Importance.max,
          ),
        );

    // ── iOS foreground display options ────────────────────────────────────
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

    // Not awaited: the system dialog must not delay `runApp`.
    if (requestPermission) {
      unawaited(FirebaseMessaging.instance.requestPermission());
    }

    // ── Background handler ────────────────────────────────────────────────
    if (backgroundHandler != null) {
      FirebaseMessaging.onBackgroundMessage(backgroundHandler);
    }

    // ── Listeners ─────────────────────────────────────────────────────────
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions
      ..clear()
      ..add(
        FirebaseMessaging.onMessage.listen((message) {
          debugPrint(
            '[FcmSetupService] foreground message — id: ${message.messageId}',
          );
          unawaited(manager.addNotification(message));
          if (shouldShowInForeground(message, defaultTargetPlatform)) {
            unawaited(
              showLocalNotification(
                message,
                channelId: channelId,
                channelName: channelName,
                channelDescription: channelDescription,
              ),
            );
          }
          onForegroundMessage?.call(message);
        }),
      )
      ..add(
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
          debugPrint(
            '[FcmSetupService] notification opened app — id: ${message.messageId}',
          );
          unawaited(manager.addNotification(message));
          onMessageOpenedApp?.call(message);
        }),
      );

    // Pick up what the background handler stored while the app was away.
    _lifecycleListener?.dispose();
    _lifecycleListener = AppLifecycleListener(
      onResume: () => unawaited(manager.reload()),
    );

    // ── Cold start: tapped a local notification ──────────────────────────
    final launch = await localNotificationsPlugin
        .getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if ((launch?.didNotificationLaunchApp ?? false) && response != null) {
      onNotificationResponse?.call(response);
    }

    // ── Cold start: tapped an FCM notification ───────────────────────────
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      debugPrint(
        '[FcmSetupService] initial message (cold start) — '
        'id: ${initialMessage.messageId}',
      );
      await manager.addNotification(initialMessage);
      onMessageOpenedApp?.call(initialMessage);
    }

    debugPrint('[FcmSetupService] initialized ✓');
  }

  /// Stores a background message so it shows up in the notification list, and
  /// displays it when the operating system will not.
  ///
  /// Call it from your background handler after `Firebase.initializeApp`.
  /// Messages with a `notification` block are already displayed by the system,
  /// so only data-only messages with a `title` or `body` are shown here.
  ///
  /// [maxNotifications] only bounds the history while the app is closed; the
  /// manager's own [NotificationManager.config] applies once it loads.
  static Future<void> handleBackgroundMessage(
    RemoteMessage message, {
    int maxNotifications = 500,
    String androidIconName = _defaultIcon,
    String channelId = _defaultChannelId,
    String channelName = _defaultChannelName,
    String channelDescription = _defaultChannelDescription,
  }) async {
    final manager = NotificationManager.withLimit(maxNotifications);
    await manager.addNotification(message);
    manager.dispose();

    if (message.notification != null || !NotificationItem.hasContent(message)) {
      return;
    }
    await _initializePlugin(androidIconName, null);
    await showLocalNotification(
      message,
      channelId: channelId,
      channelName: channelName,
      channelDescription: channelDescription,
    );
  }

  /// Displays a local notification for the given [RemoteMessage].
  ///
  /// Does nothing for silent messages (no title and no body).
  static Future<void> showLocalNotification(
    RemoteMessage message, {
    String channelId = _defaultChannelId,
    String channelName = _defaultChannelName,
    String channelDescription = _defaultChannelDescription,
  }) async {
    if (!NotificationItem.hasContent(message)) return;

    final item = NotificationItem.fromRemoteMessage(
      message,
      messageId: message.messageId ?? '',
    );

    final imageUrl = item.imageUrl;
    final image =
        imageUrl != null && defaultTargetPlatform == TargetPlatform.android
        ? await _downloadImage(imageUrl)
        : null;

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      styleInformation: image != null
          ? BigPictureStyleInformation(
              ByteArrayAndroidBitmap(image),
              hideExpandedLargeIcon: true,
            )
          : null,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    await localNotificationsPlugin.show(
      // Android ids are 32-bit; the same message replaces itself.
      id: (message.messageId?.hashCode ?? message.hashCode) & 0x7fffffff,
      title: item.title,
      body: item.body,
      notificationDetails: NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      ),
      payload: message.messageId,
    );
  }

  /// Whether a foreground message needs a local notification. On Apple
  /// platforms the system already presents messages with a `notification`
  /// block, so showing another one would duplicate it.
  @visibleForTesting
  static bool shouldShowInForeground(
    RemoteMessage message,
    TargetPlatform platform,
  ) =>
      NotificationItem.hasContent(message) &&
      (message.notification == null || platform == TargetPlatform.android);

  // ─── Internals ─────────────────────────────────────────────────────────────

  static Future<void> _initializePlugin(
    String androidIconName,
    void Function(NotificationResponse response)? onNotificationResponse,
  ) async {
    // On iOS the background handler shares this isolate: re-initialising
    // there would drop the tap callback registered by [initialize].
    if (_pluginReady && onNotificationResponse == null) return;

    // Permission is requested through FirebaseMessaging instead.
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await localNotificationsPlugin.initialize(
      settings: InitializationSettings(
        android: AndroidInitializationSettings(androidIconName),
        iOS: darwinSettings,
        macOS: darwinSettings,
      ),
      onDidReceiveNotificationResponse: onNotificationResponse,
    );
    _pluginReady = true;
  }

  /// Returns `null` on any failure: a notification without its picture is
  /// better than no notification.
  static Future<Uint8List?> _downloadImage(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      return await () async {
        final response = await (await client.getUrl(uri)).close();
        if (response.statusCode != HttpStatus.ok) return null;

        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response) {
          bytes.add(chunk);
          if (bytes.length > _maxImageBytes) return null;
        }
        return bytes.takeBytes();
      }().timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('[FcmSetupService] image download failed: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
