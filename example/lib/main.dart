import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_fcm_notifications/flutter_fcm_notifications.dart';
import 'package:provider/provider.dart';

final navigatorKey = GlobalKey<NavigatorState>();

/// Runs while the app is in the background or terminated.
@pragma('vm:entry-point')
Future<void> _backgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  await FcmSetupService.handleBackgroundMessage(message);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Reads google-services.json / GoogleService-Info.plist.
  await Firebase.initializeApp();

  final manager = NotificationManager(config: NotificationConfig.english);

  void openInbox() {
    // Waits for the first frame: on a cold start there is no navigator yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => NotificationScreen(manager: manager),
        ),
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  await FcmSetupService.initialize(
    manager,
    backgroundHandler: _backgroundHandler,
    onMessageOpenedApp: (_) => openInbox(),
    onNotificationResponse: (_) => openInbox(),
  );

  runApp(
    ChangeNotifierProvider.value(value: manager, child: const ExampleApp()),
  );
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF007AFF);
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'FCM Notifications Example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? _token;
  String _tokenStatus = 'Loading...';

  @override
  void initState() {
    super.initState();
    _loadToken();
  }

  Future<void> _loadToken() async {
    try {
      // Deprecated in firebase_messaging 17.1, but 15.x has no replacement.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (kDebugMode) debugPrint('FCM token: $token');
      if (mounted) setState(() => _token = token);
    } catch (e) {
      // e.g. an iOS simulator without an APNs token.
      if (mounted) setState(() => _tokenStatus = 'Unavailable: $e');
    }
  }

  void _copyToken() {
    Clipboard.setData(ClipboardData(text: _token!));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('FCM token copied')));
  }

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<NotificationManager>();
    final latest = manager.notifications.firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('FCM Notifications'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: Badge.count(
              count: manager.unreadCount,
              isLabelVisible: manager.unreadCount > 0,
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => NotificationScreen(manager: manager),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.inbox_outlined),
              title: Text(latest?.title ?? 'No messages yet'),
              subtitle: Text(
                latest?.body ??
                    'Send a test message from Firebase Console to this device.',
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.key),
              title: const Text('FCM token'),
              subtitle: Text(_token ?? _tokenStatus),
              trailing: IconButton(
                tooltip: 'Copy token',
                icon: const Icon(Icons.copy),
                onPressed: _token == null ? null : _copyToken,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
