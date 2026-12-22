import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class LiveSocketService {
  LiveSocketService._();

  static IO.Socket? _socket;
  static String? _currentUserId;

  static final StreamController<Map<String, dynamic>> _walletUpdatedController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _streakClaimedController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _taskProgressController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _taskClaimedController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _spinResultController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<void> _reconnectedController =
      StreamController<void>.broadcast();

  static Stream<Map<String, dynamic>> get walletUpdatedStream =>
      _walletUpdatedController.stream;
  static Stream<Map<String, dynamic>> get streakClaimedStream =>
      _streakClaimedController.stream;
  static Stream<Map<String, dynamic>> get taskProgressStream =>
      _taskProgressController.stream;
  static Stream<Map<String, dynamic>> get taskClaimedStream =>
      _taskClaimedController.stream;
  static Stream<Map<String, dynamic>> get spinResultStream =>
      _spinResultController.stream;
  static Stream<void> get reconnectedStream => _reconnectedController.stream;

  static bool get isConnected => _socket?.connected ?? false;

  /// Reads `user_id` from SharedPreferences, or decodes it from JWT `auth_token`
  /// if `user_id` is empty, then connects the socket.
  static Future<void> connectFromPrefs(String baseUrl) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? userId = prefs.getString('user_id');

      if (userId == null || userId.trim().isEmpty) {
        final token = prefs.getString('auth_token');
        if (token != null && token.isNotEmpty) {
          userId = _decodeUserIdFromJwt(token);
          if (userId != null && userId.isNotEmpty) {
            await prefs.setString('user_id', userId);
            debugPrint('[SOCKET] Decoded user_id from JWT: $userId');
          }
        }
      }

      if (userId == null || userId.trim().isEmpty) {
        debugPrint('[SOCKET] No user_id found in prefs; skipping connect.');
        return;
      }

      connect(baseUrl, userId.trim());
    } catch (e) {
      debugPrint('[SOCKET] connectFromPrefs error: $e');
    }
  }

  static String? _decodeUserIdFromJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final payloadJson = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(payloadJson);
      if (payload is Map<String, dynamic>) {
        final id = payload['id'] ?? payload['userId'] ?? payload['_id'];
        return id?.toString();
      }
    } catch (e) {
      debugPrint('[SOCKET] JWT decode error: $e');
    }
    return null;
  }

  static void connect(String baseUrl, String userId) {
    if (userId.isEmpty) return;

    if (_socket != null && _socket!.connected && _currentUserId == userId) {
      debugPrint('[SOCKET] Already connected for userId: $userId');
      return;
    }

    if (_socket != null) {
      disconnect(_currentUserId);
    }

    _currentUserId = userId;
    debugPrint('[SOCKET] Connecting to $baseUrl for userId: $userId');

    _socket = IO.io(
      baseUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .enableAutoConnect()
          .enableReconnection()
          .build(),
    );

    _socket!.onConnect((_) {
      debugPrint('[SOCKET] Connected (${_socket?.id})');
      _socket?.emit('join_user_room', {'userId': userId});
      debugPrint('[SOCKET] Emitted join_user_room for $userId');
    });

    _socket!.onReconnect((_) {
      debugPrint('[SOCKET] Reconnected (${_socket?.id})');
      _socket?.emit('join_user_room', {'userId': userId});
      debugPrint('[SOCKET] Re-emitted join_user_room for $userId');
      _reconnectedController.add(null);
    });

    _socket!.onDisconnect((reason) {
      debugPrint('[SOCKET] Disconnected: $reason');
    });

    _socket!.onConnectError((err) {
      debugPrint('[SOCKET] Connect error: $err');
    });

    _socket!.onConnectTimeout((err) {
      debugPrint('[SOCKET] Connect timeout: $err');
    });

    _socket!.onReconnectAttempt((attempt) {
      debugPrint('[SOCKET] Reconnect attempt: $attempt');
    });

    _socket!.onReconnectError((err) {
      debugPrint('[SOCKET] Reconnect error: $err');
    });

    _socket!.onReconnectFailed((err) {
      debugPrint('[SOCKET] Reconnect failed: $err');
    });

    _socket!.onError((err) {
      debugPrint('[SOCKET] Error: $err');
    });

    _socket!.on('wallet:updated', (data) {
      debugPrint('[SOCKET] wallet:updated -> $data');
      final map = _toMap(data);
      if (map != null) _walletUpdatedController.add(map);
    });

    _socket!.on('daily:streak_claimed', (data) {
      debugPrint('[SOCKET] daily:streak_claimed -> $data');
      final map = _toMap(data);
      if (map != null) _streakClaimedController.add(map);
    });

    _socket!.on('daily:task_progress', (data) {
      debugPrint('[SOCKET] daily:task_progress -> $data');
      final map = _toMap(data);
      if (map != null) _taskProgressController.add(map);
    });

    _socket!.on('daily:task_claimed', (data) {
      debugPrint('[SOCKET] daily:task_claimed -> $data');
      final map = _toMap(data);
      if (map != null) _taskClaimedController.add(map);
    });

    _socket!.on('daily:spin_result', (data) {
      debugPrint('[SOCKET] daily:spin_result -> $data');
      final map = _toMap(data);
      if (map != null) _spinResultController.add(map);
    });
  }

  static Map<String, dynamic>? _toMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return null;
  }

  static void disconnect([String? userId]) {
    final targetUserId = userId ?? _currentUserId;
    if (_socket != null) {
      if (targetUserId != null && targetUserId.isNotEmpty) {
        try {
          _socket!.emit('leave_user_room', {'userId': targetUserId});
          debugPrint('[SOCKET] Emitted leave_user_room for $targetUserId');
        } catch (e) {
          debugPrint('[SOCKET] leave_user_room error: $e');
        }
      }
      _socket!.disconnect();
      _socket!.dispose();
      _socket = null;
      _currentUserId = null;
      debugPrint('[SOCKET] Disconnected and disposed.');
    }
  }
}

