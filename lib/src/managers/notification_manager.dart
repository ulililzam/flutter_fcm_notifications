import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../config/notification_config.dart';
import '../models/notification_item.dart';

/// Manages the lifecycle of notifications — adding, reading, persisting,
/// and clearing — using a single [SharedPreferences] key for storage.
///
/// Usage:
/// ```dart
/// final manager = NotificationManager();
/// await manager.initialize();
/// await manager.addNotification(remoteMessage);
/// ```
class NotificationManager extends ChangeNotifier {
  final NotificationConfig config;

  List<NotificationItem> _notifications = [];
  bool _isInitialized = false;
  Future<void>? _initialization;
  String? _lastRaw;

  SharedPreferences? _prefs;

  static const String _storageKey = 'fcm_notifications';
  static const _uuid = Uuid();

  /// Shared by all instances so that their read-modify-write cycles never
  /// interleave.
  static Future<void> _queue = Future<void>.value();

  NotificationManager({
    this.config = const NotificationConfig(),
  });

  /// A manager that only differs from the default in how much it keeps.
  @internal
  NotificationManager.withLimit(int maxNotifications)
      : config = NotificationConfig(maxNotifications: maxNotifications);

  // ─── Public getters ──────────────────────────────────────────────────────

  /// Immutable snapshot of all stored notifications, newest first.
  List<NotificationItem> get notifications => List.unmodifiable(_notifications);

  /// Number of notifications the user has not yet opened.
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  /// Whether [initialize] has completed successfully.
  bool get isInitialized => _isInitialized;

  // ─── Lifecycle ───────────────────────────────────────────────────────────

  /// Loads persisted notifications from storage.
  ///
  /// Safe to call more than once. Every mutation waits for it, so a message
  /// that arrives while storage is still loading never overwrites history.
  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _loadFromStorage();
      _isInitialized = true;
      notifyListeners();
    } catch (e, st) {
      _initialization = null; // allow a retry
      debugPrint('[NotificationManager] initialize failed: $e\n$st');
      rethrow;
    }
  }

  // ─── Mutations ───────────────────────────────────────────────────────────

  /// Re-reads storage, picking up messages saved by the background handler.
  Future<void> reload() => _serialized(() async {
        await initialize();
        await _prefs!.reload();
        _loadFromStorage();
        notifyListeners();
      });

  /// Converts [message] into a [NotificationItem] and prepends it to the
  /// list. Ignores duplicate message IDs and silent messages (no title and
  /// no body).
  Future<void> addNotification(RemoteMessage message) {
    if (!NotificationItem.hasContent(message)) return Future<void>.value();
    // Resolve a guaranteed-non-null ID: prefer Firebase's, fall back to UUID.
    final messageId = (message.messageId?.isNotEmpty ?? false)
        ? message.messageId!
        : _uuid.v4();
    final item = NotificationItem.fromRemoteMessage(
      message,
      messageId: messageId,
      timestamp: DateTime.now(),
    );

    return _update(() {
      if (_notifications.any((n) => n.messageId == messageId)) return false;
      _notifications.insert(0, item);
      _trim();
      return true;
    });
  }

  /// Marks the notification with [messageId] as read. No-ops if not found
  /// or already read.
  Future<void> markAsRead(String messageId) => _update(() {
        final index =
            _notifications.indexWhere((n) => n.messageId == messageId);
        if (index == -1 || _notifications[index].isRead) return false;
        _notifications[index] = _notifications[index].copyWith(isRead: true);
        return true;
      });

  /// Marks every unread notification as read.
  Future<void> markAllAsRead() => _update(() {
        if (unreadCount == 0) return false;
        _notifications =
            _notifications.map((n) => n.copyWith(isRead: true)).toList();
        return true;
      });

  /// Removes the notification with [messageId]. No-ops if not found.
  Future<void> removeNotification(String messageId) => _update(() {
        final before = _notifications.length;
        _notifications.removeWhere((n) => n.messageId == messageId);
        return _notifications.length != before;
      });

  /// Deletes all notifications from memory and storage.
  Future<void> clearAll() => _update(() {
        _notifications.clear();
        return true;
      });

  /// Applies [change] on top of what is currently stored (another isolate may
  /// have written since the last read), then persists and notifies listeners.
  Future<void> _update(bool Function() change) => _serialized(() async {
        await initialize();
        await _prefs!.reload();
        final changedElsewhere = _loadFromStorage();
        if (change()) {
          await _persist();
        } else if (!changedElsewhere) {
          return;
        }
        notifyListeners();
      });

  static Future<void> _serialized(Future<void> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.catchError((_) {});
    return result;
  }

  // ─── Persistence ─────────────────────────────────────────────────────────

  /// Returns whether storage differs from what this instance last saw.
  bool _loadFromStorage() {
    final raw = _prefs?.getString(_storageKey);
    final loaded = <NotificationItem>[];

    if (raw != null) {
      try {
        for (final entry in jsonDecode(raw) as List<dynamic>) {
          // One unreadable entry must not take the rest of the history with it.
          try {
            loaded.add(
              NotificationItem.fromJson(entry as Map<String, dynamic>),
            );
          } catch (e) {
            debugPrint('[NotificationManager] skipped a corrupt entry: $e');
          }
        }
      } catch (e) {
        debugPrint('[NotificationManager] stored history is unreadable: $e');
      }
    }

    _notifications = loaded;
    _trim();

    final changed = raw != _lastRaw;
    _lastRaw = raw;
    return changed;
  }

  void _trim() {
    final max = config.maxNotifications;
    if (_notifications.length > max) {
      _notifications.removeRange(max, _notifications.length);
    }
  }

  Future<void> _persist() async {
    try {
      final json = jsonEncode(_notifications.map((n) => n.toJson()).toList());
      await _prefs!.setString(_storageKey, json);
      _lastRaw = json;
    } catch (e) {
      debugPrint('[NotificationManager] _persist failed: $e');
    }
  }

  // ─── ChangeNotifier override ─────────────────────────────────────────────

  @override
  void dispose() {
    _notifications.clear();
    super.dispose();
  }
}
