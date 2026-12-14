import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fcm_notifications/flutter_fcm_notifications.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

const _withNotification = RemoteMessage(
  messageId: 'n',
  notification: RemoteNotification(title: 'T', body: 'B'),
);
const _dataOnly = RemoteMessage(messageId: 'd', data: {'title': 'T'});
const _silent = RemoteMessage(messageId: 's', data: {'type': 'sync'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    // On a device the Dart plugin registrant does this.
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          return call.method == 'initialize' ? true : null;
        });
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<List<String>> storedIds() async {
    final manager = NotificationManager();
    await manager.initialize();
    return manager.notifications.map((n) => n.messageId).toList();
  }

  Iterable<String> shown() =>
      calls.where((c) => c.method == 'show').map((c) => c.method);

  test('background notification message is stored, not shown twice', () async {
    await FcmSetupService.handleBackgroundMessage(_withNotification);
    expect(await storedIds(), ['n']);
    expect(shown(), isEmpty);
  });

  test('background data message is stored and shown', () async {
    await FcmSetupService.handleBackgroundMessage(_dataOnly);
    expect(await storedIds(), ['d']);
    expect(shown(), hasLength(1));
  });

  test('silent message is neither stored nor shown', () async {
    await FcmSetupService.handleBackgroundMessage(_silent);
    expect(await storedIds(), isEmpty);
    expect(shown(), isEmpty);
  });

  test('foreground display never duplicates the system banner on iOS', () {
    bool show(RemoteMessage m, TargetPlatform p) =>
        FcmSetupService.shouldShowInForeground(m, p);

    expect(show(_withNotification, TargetPlatform.android), isTrue);
    expect(show(_withNotification, TargetPlatform.iOS), isFalse);
    expect(show(_dataOnly, TargetPlatform.iOS), isTrue);
    expect(show(_silent, TargetPlatform.android), isFalse);
  });
}
