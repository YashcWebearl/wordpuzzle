import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../widget/base_url.dart'; // for LURL
import '../widget/checkinternet.dart';
import '../widget/top_task_snackbar.dart';

/// Unified Daily Streak Rewards, Tasks & Lucky Spin Hub Service for Word Puzzle
/// Compliant with WORD_PUZZLE_DAILY_SYSTEM_API_GUIDE.md
/// Game Name: 'Wordix'
class DailyService {
  static final DailyService _instance = DailyService._internal();
  factory DailyService() => _instance;
  DailyService._internal();

  static const List<int> defaultRewardsConfig = [
    100, // Day 1
    150, // Day 2
    200, // Day 3
    300, // Day 4
    450, // Day 5
    600, // Day 6
    1200, // Day 7 (MEGA CHEST)
  ];

  static const List<Map<String, dynamic>> defaultDailyTasks = [
    {
      'taskKey': 'play_wordix',
      'title': 'Word Finder',
      'description': 'Play 3 levels in Wordix Word Search',
      'target': 3,
      'total': 3,
      'coins': 100,
      'gameScope': 'wordix',
    },
    {
      'taskKey': 'win_wordix',
      'title': 'Grid Conqueror',
      'description': 'Complete 2 Wordix Word Search levels',
      'target': 2,
      'total': 2,
      'coins': 150,
      'gameScope': 'wordix',
    },
    {
      'taskKey': 'play_crossword',
      'title': 'Wheel Weaver',
      'description': 'Play 3 Crossword Word Connect levels',
      'target': 3,
      'total': 3,
      'coins': 100,
      'gameScope': 'crossword',
    },
    {
      'taskKey': 'win_crossword',
      'title': 'Crossword Maestro',
      'description': 'Solve 2 Crossword levels',
      'target': 2,
      'total': 2,
      'coins': 150,
      'gameScope': 'crossword',
    },
    {
      'taskKey': 'play_scramble',
      'title': 'Letter Unscrambler',
      'description': 'Play 3 Word Scramble levels',
      'target': 3,
      'total': 3,
      'coins': 100,
      'gameScope': 'scramble',
    },
    {
      'taskKey': 'win_scramble',
      'title': 'Master Speller',
      'description': 'Complete 2 Word Scramble levels',
      'target': 2,
      'total': 2,
      'coins': 150,
      'gameScope': 'scramble',
    },
    {
      'taskKey': 'play_balloon',
      'title': 'Balloon Savior',
      'description': 'Play 3 Balloon Rescue levels',
      'target': 3,
      'total': 3,
      'coins': 100,
      'gameScope': 'balloon',
    },
    {
      'taskKey': 'win_balloon',
      'title': 'Sky Guardian',
      'description': 'Complete 2 Balloon Rescue levels',
      'target': 2,
      'total': 2,
      'coins': 150,
      'gameScope': 'balloon',
    },
    {
      'taskKey': 'word_master_duo',
      'title': 'Dual Scholar',
      'description': 'Play both Wordix & Crossword today',
      'target': 2,
      'total': 2,
      'coins': 200,
      'gameScope': 'all',
    },
    {
      'taskKey': 'use_hint',
      'title': 'Clue Seeker',
      'description': 'Use 2 hints or shuffles in any game',
      'target': 2,
      'total': 2,
      'coins': 80,
      'gameScope': 'all',
    },
    {
      'taskKey': 'spin_wheel_task',
      'title': 'Fortune Seeker',
      'description': 'Spin the Lucky Wheel 1 time',
      'target': 1,
      'total': 1,
      'coins': 50,
      'gameScope': 'all',
    },
    {
      'taskKey': 'watch_ad',
      'title': 'Bonus Hunter',
      'description': 'Watch 2 rewarded ads',
      'target': 2,
      'total': 2,
      'coins': 80,
      'gameScope': 'all',
    },
  ];

  String _getTodayString() {
    final now = DateTime.now();
    return "${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
  }

  Future<String> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString('user_id') ?? prefs.getString('email') ?? '';
    if (uid.isNotEmpty) return uid.trim().toLowerCase();
    final token = prefs.getString('auth_token') ?? '';
    if (token.isNotEmpty) {
      return token.length > 20 ? token.substring(token.length - 20) : token;
    }
    return 'default_user';
  }

  Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';
    return {
      'Content-Type': 'application/json',
      'ngrok-skip-browser-warning': 'true',
      if (token.isNotEmpty)
        'Authorization': token.startsWith('Bearer ') ? token : 'Bearer $token',
    };
  }

  /// 1. GET /api/daily/status
  Future<Map<String, dynamic>> getDailyStatus(
      {String gameName = 'Wordix'}) async {
    final prefs = await SharedPreferences.getInstance();
    final todayStr = _getTodayString();
    final userId = await _getUserId();

    try {
      final headers = await _getHeaders();
      await _flushPendingTaskProgress(prefs, userId, todayStr, headers);
      final url = Uri.parse('$LURL/api/daily/status?gameName=$gameName');
      debugPrint('🔄 [DailyService] getDailyStatus URL: $url | userId: $userId');
      
      final response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 8));

      debugPrint('📥 [DailyService] getDailyStatus [${response.statusCode}] response: ${response.body}');

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic> &&
            (decoded['success'] == true || decoded['data'] != null)) {
          // Normalize root map to handle both `{ "success": true, "data": { ... } }` and `{ "success": true, ... }`
          final Map<String, dynamic> root =
              (decoded['data'] is Map<String, dynamic>)
                  ? Map<String, dynamic>.from(decoded['data'] as Map)
                  : Map<String, dynamic>.from(decoded);

          final rawTasks = (root['dailyTasks'] ??
              root['tasks'] ??
              decoded['dailyTasks'] ??
              decoded['tasks']) as List<dynamic>?;

          if (rawTasks != null) {
            // First pass: gather actual Wordix & Crossword activity
            int wordixPlayedCount = (prefs.getInt(
                        'task_progress_${userId}_${todayStr}_play_wordix') ??
                    0) +
                (prefs.getInt(
                        'task_progress_${userId}_${todayStr}_win_wordix') ??
                    0);
            int crosswordPlayedCount = (prefs.getInt(
                        'task_progress_${userId}_${todayStr}_play_crossword') ??
                    0) +
                (prefs.getInt(
                        'task_progress_${userId}_${todayStr}_win_crossword') ??
                    0);

            for (var t in rawTasks) {
              if (t is Map) {
                final key = (t['taskKey'] ?? t['key'])?.toString() ?? '';
                final remoteProg = (t['progress'] as num?)?.toInt() ?? 0;
                if (key == 'play_wordix' || key == 'win_wordix') {
                  if (remoteProg > wordixPlayedCount) {
                    wordixPlayedCount = remoteProg;
                  }
                } else if (key == 'play_crossword' || key == 'win_crossword') {
                  if (remoteProg > crosswordPlayedCount) {
                    crosswordPlayedCount = remoteProg;
                  }
                }
              }
            }

            final bool hasWordix = wordixPlayedCount > 0;
            final bool hasCross = crosswordPlayedCount > 0;
            final int trueDuoProg = (hasWordix ? 1 : 0) + (hasCross ? 1 : 0);
            final bool trueDuoCompleted = trueDuoProg >= 2;

            final List<Map<String, dynamic>> processedTasks = [];

            for (var t in rawTasks) {
              if (t is Map) {
                final taskMap = Map<String, dynamic>.from(t);
                final key = (taskMap['taskKey'] ?? taskMap['key'])?.toString() ?? '';
                taskMap['taskKey'] = key;

                final int total = (taskMap['total'] as num?)?.toInt() ??
                    (taskMap['target'] as num?)?.toInt() ??
                    1;
                final bool localClaimed =
                    prefs.getBool('task_claimed_${userId}_${todayStr}_$key') ??
                        false;
                final bool serverClaimed =
                    taskMap['isClaimed'] == true || taskMap['claimed'] == true;
                final isClaimed = localClaimed || serverClaimed;
                int remoteProg = (taskMap['progress'] as num?)?.toInt() ?? 0;

                // When already claimed, progress MUST equal total and completed MUST be true
                if (isClaimed) {
                  remoteProg = total;
                }

                bool isCompleted = isClaimed ||
                    (taskMap['isCompleted'] == true) ||
                    (taskMap['completed'] == true) ||
                    (remoteProg >= total);

                // Strictly enforce Dual Scholar (word_master_duo) rule:
                if (key == 'word_master_duo') {
                  if (!isClaimed) {
                    remoteProg = trueDuoProg;
                    isCompleted = trueDuoCompleted;
                  } else {
                    remoteProg = 2;
                    isCompleted = true;
                  }
                }

                taskMap['progress'] = math.min<int>(remoteProg, total);
                taskMap['total'] = total;
                taskMap['target'] = total;
                taskMap['isCompleted'] = isCompleted;
                taskMap['isClaimed'] = isClaimed;

                // Sync to user-and-day scoped local cache
                await prefs.setInt(
                    'task_progress_${userId}_${todayStr}_$key', taskMap['progress'] as int);
                await prefs.setBool(
                    'task_claimed_${userId}_${todayStr}_$key', isClaimed);

                // If already completed or already claimed on backend, mark as notified so snackbar NEVER pops up again
                if (isCompleted || isClaimed) {
                  await prefs.setBool(
                      'task_top_notified_${userId}_${todayStr}_$key', true);
                  TopTaskSnackBar.markNotified(key, todayStr, userId: userId);
                } else {
                  // If NOT completed on backend, ensure notification is NOT prematurely locked
                  await prefs.setBool(
                      'task_top_notified_${userId}_${todayStr}_$key', false);
                }

                processedTasks.add(taskMap);
              }
            }

            // Ensure all 12 standard tasks are present in root['dailyTasks']
            for (var def in defaultDailyTasks) {
              final defKey = def['taskKey'];
              if (!processedTasks.any((p) => p['taskKey'] == defKey)) {
                final defMap = Map<String, dynamic>.from(def);
                final p = prefs.getInt('task_progress_${userId}_${todayStr}_$defKey') ?? 0;
                final c = prefs.getBool('task_claimed_${userId}_${todayStr}_$defKey') ?? false;
                final int tot = (defMap['total'] as num?)?.toInt() ?? 1;
                defMap['progress'] = c ? tot : math.min<int>(p, tot);
                defMap['isClaimed'] = c;
                defMap['isCompleted'] = c || (defMap['progress'] as int) >= tot;
                processedTasks.add(defMap);
              }
            }

            root['dailyTasks'] = processedTasks;
          }

          // Ensure streak, spin, and rewardsCatalog are present in root
          if (root['streak'] == null && decoded['streak'] != null) {
            root['streak'] = decoded['streak'];
          }
          if (root['streak'] is Map) {
            final streakMap = Map<String, dynamic>.from(root['streak'] as Map);
            final String? cycleStart = streakMap['cycleStartDate']?.toString();
            if (cycleStart != null && cycleStart.isNotEmpty) {
              await prefs.setString(
                  'daily_streak_cycle_start_$userId', cycleStart);
            }
            if (streakMap['claimedDays'] is List) {
              final syncedDays = (streakMap['claimedDays'] as List)
                  .map((e) => (e as num?)?.toInt())
                  .whereType<int>()
                  .toList();
              await prefs.setStringList(
                'daily_streak_claimed_days_$userId',
                syncedDays.map((d) => d.toString()).toList(),
              );
              streakMap['claimedDays'] = syncedDays;
            }
            final int unlockedDay = (streakMap['unlockedDay'] as num?)?.toInt() ??
                (streakMap['currentDay'] as num?)?.toInt() ??
                1;
            streakMap['unlockedDay'] = unlockedDay;
            final List<int> claimedDays = (streakMap['claimedDays'] as List?)
                    ?.map((e) => (e as num?)?.toInt())
                    .whereType<int>()
                    .toList() ??
                [];
            final List<int> claimableDays = (streakMap['claimableDays'] as List?)
                    ?.map((e) => (e as num?)?.toInt())
                    .whereType<int>()
                    .toList() ??
                [
                  for (int d = 1; d <= unlockedDay; d++)
                    if (!claimedDays.contains(d)) d
                ];
            streakMap['claimableDays'] = claimableDays;

            final lastStreakClaim =
                prefs.getString('daily_streak_claimed_date_$userId');
            if (lastStreakClaim == todayStr && claimableDays.isEmpty) {
              streakMap['isTodayClaimed'] = true;
              streakMap['canClaim'] = false;
            }
            root['streak'] = streakMap;
          }
          if (root['spin'] == null && decoded['spin'] != null) {
            root['spin'] = decoded['spin'];
          }
          if (root['rewardsCatalog'] == null && decoded['rewardsCatalog'] != null) {
            root['rewardsCatalog'] = decoded['rewardsCatalog'];
          }
          final rawPrev = root['unclaimedPreviousTasks'] ??
              decoded['unclaimedPreviousTasks'];
          if (rawPrev is List) {
            root['unclaimedPreviousTasks'] = rawPrev
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          } else {
            root['unclaimedPreviousTasks'] = <Map<String, dynamic>>[];
          }
          root['success'] = true;

          await _cacheBackendStatus(root,
              userId: userId, todayStr: todayStr);
          return root;
        }
      }
    } catch (e) {
      debugPrint(
          'DailyService: Backend status error: $e. Falling back to local cache.');
    }

    return await getLocalCachedStatus();
  }

  int _computeUnlockedDay(String cycleStartStr, String todayStr) {
    try {
      final start = DateTime.parse(cycleStartStr);
      final today = DateTime.parse(todayStr);
      final diff = DateTime(today.year, today.month, today.day)
          .difference(DateTime(start.year, start.month, start.day))
          .inDays;
      return (diff + 1).clamp(1, 7);
    } catch (_) {
      return 1;
    }
  }

  Future<List<int>> _getStoredClaimedDays(
      SharedPreferences prefs, String userId) async {
    final raw = prefs.getStringList('daily_streak_claimed_days_$userId') ?? [];
    return raw.map((e) => int.tryParse(e)).whereType<int>().toList();
  }

  Future<void> _saveClaimedDays(
      SharedPreferences prefs, String userId, List<int> days) async {
    final sorted = days.toSet().toList()..sort();
    await prefs.setStringList(
      'daily_streak_claimed_days_$userId',
      sorted.map((d) => d.toString()).toList(),
    );
  }

  /// 2. POST /api/daily/claim-streak
  Future<Map<String, dynamic>> claimStreak({
    String gameName = 'Wordix',
    int? day,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final todayStr = _getTodayString();
    final userId = await _getUserId();

    final storedClaimed = await _getStoredClaimedDays(prefs, userId);
    if (day != null && storedClaimed.contains(day)) {
      return {
        'success': false,
        'message': 'Day $day already claimed!',
      };
    }

    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$LURL/api/daily/claim-streak');
      final payload = <String, dynamic>{'gameName': gameName};
      if (day != null) {
        payload['day'] = day;
      }
      final body = json.encode(payload);

      final response = await http
          .post(url, headers: headers, body: body)
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic> && decoded['success'] == true) {
          final data = decoded['data'] ?? {};
          final int claimedDay = (data['claimedDay'] as int?) ?? day ?? 1;

          final updatedDays = {...storedClaimed, claimedDay}.toList();
          await _saveClaimedDays(prefs, userId, updatedDays);
          await prefs.setString('daily_streak_claimed_date_$userId', todayStr);
          await prefs.setInt('daily_streak_current_day_$userId',
              claimedDay >= 7 ? 1 : claimedDay + 1);

          return decoded;
        }
      } else {
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            if (decoded['message']?.toString().toLowerCase().contains('already') == true &&
                day != null) {
              await _saveClaimedDays(prefs, userId, [...storedClaimed, day]);
            }
            return {
              'success': false,
              'message': decoded['message'] ?? 'Already claimed.',
            };
          }
        } catch (_) {}
        return {
          'success': false,
          'message': 'Already claimed or unavailable.',
        };
      }
    } catch (e) {
      debugPrint('DailyService: claimStreak error: $e');
      return {
        'success': false,
        'message': 'Network error. Please check your internet and try again.',
      };
    }

    return {
      'success': false,
      'message': 'Unable to claim reward. Please try again.',
    };
  }

  Future<Map<String, dynamic>> _claimStreakLocally(
    SharedPreferences prefs,
    String userId,
    String todayStr, {
    int? day,
  }) async {
    String cycleStart =
        prefs.getString('daily_streak_cycle_start_$userId') ?? todayStr;
    await prefs.setString('daily_streak_cycle_start_$userId', cycleStart);

    final int unlockedDay = _computeUnlockedDay(cycleStart, todayStr);
    final claimedDays = await _getStoredClaimedDays(prefs, userId);

    int? targetDay = day;
    if (targetDay == null) {
      for (int d = 1; d <= unlockedDay; d++) {
        if (!claimedDays.contains(d)) {
          targetDay = d;
          break;
        }
      }
    }

    if (targetDay == null || targetDay > unlockedDay) {
      return {
        'success': false,
        'message': 'No claimable streak days available right now.',
      };
    }

    if (claimedDays.contains(targetDay)) {
      return {
        'success': false,
        'message': 'Day $targetDay already claimed!',
      };
    }

    final rewardCoins = defaultRewardsConfig[(targetDay - 1).clamp(0, 6)];
    final currentCoins = prefs.getInt('user_coins') ?? 0;
    await prefs.setInt('user_coins', currentCoins + rewardCoins);
    final updatedDays = {...claimedDays, targetDay}.toList()..sort();
    await _saveClaimedDays(prefs, userId, updatedDays);
    await prefs.setString('daily_streak_claimed_date_$userId', todayStr);
    await prefs.setInt('daily_streak_current_day_$userId',
        targetDay >= 7 ? 1 : targetDay + 1);

    return {
      'success': true,
      'message': '🎉 Day $targetDay Reward Claimed Successfully!',
      'data': {
        'claimedDay': targetDay,
        'coinsAwarded': rewardCoins,
        'claimedDays': updatedDays,
        'nextDay': targetDay >= 7 ? 1 : targetDay + 1,
      },
    };
  }

  String _pendingProgressKey(String userId, String todayStr) =>
      'pending_task_progress_${userId}_$todayStr';

  Future<void> _enqueuePendingTaskProgress(
    SharedPreferences prefs,
    String userId,
    String todayStr,
    String taskKey,
    int increment,
    String gameName,
  ) async {
    try {
      final key = _pendingProgressKey(userId, todayStr);
      final raw = prefs.getString(key);
      final Map<String, dynamic> pending =
          (raw != null && raw.isNotEmpty) ? json.decode(raw) : {};
      final existing = pending[taskKey] as Map<String, dynamic>?;
      final int currentInc = (existing?['increment'] as num?)?.toInt() ?? 0;
      pending[taskKey] = {
        'increment': currentInc + increment,
        'gameName': gameName,
      };
      await prefs.setString(key, json.encode(pending));
    } catch (_) {}
  }

  Future<void> _dequeuePendingTaskProgress(
    SharedPreferences prefs,
    String userId,
    String todayStr,
    String taskKey,
    int increment,
  ) async {
    try {
      final key = _pendingProgressKey(userId, todayStr);
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return;
      final Map<String, dynamic> pending = json.decode(raw);
      final existing = pending[taskKey] as Map<String, dynamic>?;
      if (existing == null) return;
      final int remaining =
          ((existing['increment'] as num?)?.toInt() ?? 0) - increment;
      if (remaining <= 0) {
        pending.remove(taskKey);
      } else {
        existing['increment'] = remaining;
        pending[taskKey] = existing;
      }
      if (pending.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, json.encode(pending));
      }
    } catch (_) {}
  }

  Future<void>? _activeFlushFuture;
  final Set<String> _inFlightTaskKeys = {};

  Future<void> _flushPendingTaskProgress(
    SharedPreferences prefs,
    String userId,
    String todayStr,
    Map<String, String> headers,
  ) async {
    if (_activeFlushFuture != null) {
      await _activeFlushFuture;
      return;
    }
    _activeFlushFuture = () async {
      try {
        final key = _pendingProgressKey(userId, todayStr);
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) return;
        final Map<String, dynamic> pending = json.decode(raw);
        if (pending.isEmpty) return;

        final url = Uri.parse('$LURL/api/daily/task-progress');
        for (final entry in pending.entries.toList()) {
          if (_inFlightTaskKeys.contains(entry.key)) continue;
          final item = entry.value as Map<String, dynamic>?;
          final int inc = (item?['increment'] as num?)?.toInt() ?? 0;
          final String gName = item?['gameName']?.toString() ?? 'Wordix';
          if (inc <= 0) {
            await _dequeuePendingTaskProgress(
                prefs, userId, todayStr, entry.key, inc);
            continue;
          }
          try {
            final response = await http
                .post(
                  url,
                  headers: headers,
                  body: json.encode({
                    'taskKey': entry.key,
                    'increment': inc,
                    'gameName': gName,
                  }),
                )
                .timeout(const Duration(seconds: 6));
            if (response.statusCode == 200) {
              await _dequeuePendingTaskProgress(
                  prefs, userId, todayStr, entry.key, inc);
            }
          } catch (_) {}
        }
      } catch (_) {}
    }();
    try {
      await _activeFlushFuture;
    } finally {
      _activeFlushFuture = null;
    }
  }

  /// 3. POST /api/daily/task-progress
  Future<Map<String, dynamic>?> updateTaskProgress({
    required String taskKey,
    int increment = 1,
    String gameName = 'Wordix',
    bool showSnackbar = true,
  }) async {
    // Skip daily task progress completely when offline
    final isOnline = await hasInternetConnection();
    if (!isOnline) {
      debugPrint(
          '📴 [DailyService] Offline: skipping task progress for $taskKey');
      return null;
    }

    final match = defaultDailyTasks.firstWhere(
      (t) => t['taskKey'] == taskKey,
      orElse: () => <String, dynamic>{},
    );
    // Ignore invalid task keys that are not part of the official 12 daily tasks
    if (match.isEmpty) return null;

    final prefs = await SharedPreferences.getInstance();
    final todayStr = _getTodayString();
    final userId = await _getUserId();

    // 1. Update locally first (scoped to userId and date) & persist pending sync
    final progKey = 'task_progress_${userId}_${todayStr}_$taskKey';
    final isAlreadyClaimed =
        prefs.getBool('task_claimed_${userId}_${todayStr}_$taskKey') ?? false;
    final isAlreadyNotified =
        prefs.getBool('task_top_notified_${userId}_${todayStr}_$taskKey') ??
            false;

    final int oldProg = prefs.getInt(progKey) ?? 0;
    final int localProg = oldProg + increment;
    await prefs.setInt(progKey, localProg);
    debugPrint(
        '📝 [DailyService] Local update (NO offline enqueue): $taskKey $oldProg -> $localProg (+$increment)');

    final target = (match['target'] as int?) ?? 2;
    final taskTitle = match['title']?.toString() ?? '';
    final coinsReward = (match['coins'] as int?) ?? 100;

    // A task was JUST completed on this increment IF:
    // oldProg was below target AND localProg reaches or exceeds target
    final bool justCompletedLocally = (oldProg < target && localProg >= target);

    Map<String, dynamic>? backendResult;
    bool backendJustCompleted = false;

    // 2. Sync to Backend (single attempt — no pending retry queue to avoid double-counting on connection abort)
    _inFlightTaskKeys.add(taskKey);
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$LURL/api/daily/task-progress');
      final body = json.encode({
        'taskKey': taskKey,
        'increment': increment,
        'gameName': gameName,
      });

      debugPrint(
          '🚀 [DailyService] POST task-progress: $url | body: $body');
      final response = await http
          .post(url, headers: headers, body: body)
          .timeout(const Duration(seconds: 6));

      debugPrint(
          '📡 [DailyService] task-progress response: ${response.statusCode} | ${response.body}');
      if (response.statusCode == 200) {
        backendResult = json.decode(response.body);
        if (backendResult != null && backendResult['data'] != null) {
          final data = backendResult['data'] as Map<String, dynamic>;
          if (data['isCompleted'] == true || data['completed'] == true) {
            backendJustCompleted = true;
          }
        }
      }
    } catch (e) {
      debugPrint(
          '⚠️ [DailyService] updateTaskProgress backend error (not re-queued to prevent double-count): $e');
    } finally {
      _inFlightTaskKeys.remove(taskKey);
    }

    final bool justCompleted =
        justCompletedLocally || (backendJustCompleted && oldProg < target);

    debugPrint(
        '🎯 [DailyService] updateTaskProgress: $taskKey (old: $oldProg, new: $localProg, target: $target, justCompleted: $justCompleted, notified: $isAlreadyNotified)');

    // 4. Trigger TOP SNACKBAR on any screen STRICTLY ONCE if just completed right now
    if (showSnackbar &&
        justCompleted &&
        !isAlreadyNotified &&
        !isAlreadyClaimed) {
      debugPrint('📢 [DailyService] Triggering TopTaskSnackBar for $taskKey');
      final notifiedKey = 'task_top_notified_${userId}_${todayStr}_$taskKey';
      await prefs.setBool(notifiedKey, true);
      TopTaskSnackBar.showTaskCompleted(
        taskKey: taskKey,
        title: taskTitle.isNotEmpty ? taskTitle : null,
        coins: coinsReward,
        userId: userId,
      );
    }

    // 5. Check Dual Scholar (word_master_duo) ONLY when playing Wordix or Crossword
    if (taskKey == 'play_wordix' ||
        taskKey == 'play_crossword' ||
        taskKey == 'win_wordix' ||
        taskKey == 'win_crossword') {
      final duoNotifiedKey =
          'task_top_notified_${userId}_${todayStr}_word_master_duo';
      final duoAlreadyNotified = prefs.getBool(duoNotifiedKey) ?? false;
      final duoAlreadyClaimed =
          prefs.getBool('task_claimed_${userId}_${todayStr}_word_master_duo') ??
              false;

      final bool wordixPlayed =
          (prefs.getInt('task_progress_${userId}_${todayStr}_play_wordix') ??
                      0) >
                  0 ||
              (prefs.getInt('task_progress_${userId}_${todayStr}_win_wordix') ??
                      0) >
                  0;
      final bool crossPlayed = (prefs.getInt(
                      'task_progress_${userId}_${todayStr}_play_crossword') ??
                  0) >
              0 ||
          (prefs.getInt('task_progress_${userId}_${todayStr}_win_crossword') ??
                  0) >
              0;

      final int duoProg = (wordixPlayed ? 1 : 0) + (crossPlayed ? 1 : 0);
      await prefs.setInt(
          'task_progress_${userId}_${todayStr}_word_master_duo', duoProg);

      // Only complete and notify when BOTH Wordix AND Crossword have been played!
      if (wordixPlayed &&
          crossPlayed &&
          !duoAlreadyNotified &&
          !duoAlreadyClaimed) {
        await prefs.setBool(duoNotifiedKey, true);
        TopTaskSnackBar.showTaskCompleted(
          taskKey: 'word_master_duo',
          title: 'Dual Scholar',
          coins: 200,
          userId: userId,
        );
      }
    }

    return backendResult;
  }

  /// Show TopTaskSnackBar after an Ad completes if the task reached its target and hasn't been notified yet.
  Future<void> notifyIfCompleted(String taskKey) async {
    // Skip daily task progress completely when offline
    final isOnline = await hasInternetConnection();
    if (!isOnline) {
      debugPrint(
          '📴 [DailyService] Offline: skipping task progress for $taskKey');
      return;
    }

    final match = defaultDailyTasks.firstWhere(
      (t) => t['taskKey'] == taskKey,
      orElse: () => <String, dynamic>{},
    );
    if (match.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final todayStr = _getTodayString();
    final userId = await _getUserId();

    final progKey = 'task_progress_${userId}_${todayStr}_$taskKey';
    final notifiedKey = 'task_top_notified_${userId}_${todayStr}_$taskKey';
    final claimedKey = 'task_claimed_${userId}_${todayStr}_$taskKey';

    final int prog = prefs.getInt(progKey) ?? 0;
    final int target = (match['target'] as int?) ?? 2;
    final bool isAlreadyNotified = prefs.getBool(notifiedKey) ?? false;
    final bool isAlreadyClaimed = prefs.getBool(claimedKey) ?? false;

    if (prog >= target && !isAlreadyNotified && !isAlreadyClaimed) {
      await prefs.setBool(notifiedKey, true);
      final taskTitle = match['title']?.toString() ?? '';
      final coinsReward = (match['coins'] as int?) ?? 100;
      TopTaskSnackBar.showTaskCompleted(
        taskKey: taskKey,
        title: taskTitle.isNotEmpty ? taskTitle : null,
        coins: coinsReward,
        userId: userId,
      );
    }
  }

  /// 4. POST /api/daily/claim-task
  Future<Map<String, dynamic>> claimTask({
    required String taskKey,
    int coins = 100,
    String gameName = 'Wordix',
    String? dateString,
    bool skipCacheUpdate = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final todayStr = _getTodayString();
    final userId = await _getUserId();
    final bool isPreviousDay = dateString != null &&
        dateString.isNotEmpty &&
        dateString != todayStr;
    final String claimDateKey = isPreviousDay ? dateString : todayStr;

    // 🛡️ Strict idempotency check: Never allow double task claim for the target date!
    final bool isAlreadyClaimed =
        prefs.getBool('task_claimed_${userId}_${claimDateKey}_$taskKey') ??
            false;
    if (isAlreadyClaimed) {
      return {
        'success': false,
        'message': isPreviousDay
            ? 'Previous task reward already claimed!'
            : 'Task reward already claimed today!',
      };
    }

    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$LURL/api/daily/claim-task');
      final payload = <String, dynamic>{
        'taskKey': taskKey,
        'gameName': gameName,
        if (dateString != null && dateString.isNotEmpty)
          'dateString': dateString,
      };
      final body = json.encode(payload);

      debugPrint('🔄 [DailyService] claimTask: $taskKey (date: $claimDateKey) -> $url');
      final response = await http
          .post(url, headers: headers, body: body)
          .timeout(const Duration(seconds: 15));

      debugPrint(
          '📥 [DailyService] claimTask [$taskKey] code: ${response.statusCode}, body: ${response.body}');

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic> && decoded['success'] == true) {
          await prefs.setBool(
              'task_claimed_${userId}_${claimDateKey}_$taskKey', true);
          if (isPreviousDay && !skipCacheUpdate) {
            await removePreviousTasksFromCache([
              {'taskKey': taskKey, 'dateString': dateString},
            ]);
          }
          return decoded;
        }
      } else {
        // Server returned 400 (already claimed) or another non-200 status code
        // 🛡️ DO NOT fall through to Local Fallback! Mark claimed locally and return error!
        await prefs.setBool(
            'task_claimed_${userId}_${claimDateKey}_$taskKey', true);
        if (isPreviousDay && !skipCacheUpdate) {
          await removePreviousTasksFromCache([
            {'taskKey': taskKey, 'dateString': dateString},
          ]);
        }
        try {
          final decoded = json.decode(response.body);
          if (decoded is Map<String, dynamic>) {
            return {
              'success': false,
              'message': decoded['message'] ?? 'Task reward already claimed.',
            };
          }
        } catch (_) {}
        return {
          'success': false,
          'message': 'Task reward already claimed or unavailable.',
        };
      }
    } catch (e) {
      debugPrint('DailyService: claimTask backend error: $e');
      if (isPreviousDay) {
        return {
          'success': false,
          'message':
              'Internet connection required to claim previous day rewards.',
        };
      }
    }

    if (isPreviousDay) {
      return {
        'success': false,
        'message': 'Unable to claim previous day task right now.',
      };
    }

    return {
      'success': false,
      'message': 'Internet connection required to claim reward.',
    };
  }

  /// Removes claimed previous-day tasks from the local status cache in a single write.
  Future<void> removePreviousTasksFromCache(
      List<Map<String, dynamic>> claimedItems) async {
    if (claimedItems.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = await _getUserId();
      final todayStr = _getTodayString();
      final cacheKey = 'daily_status_full_cache_${userId}_$todayStr';
      final cachedStr = prefs.getString(cacheKey);
      if (cachedStr == null || cachedStr.isEmpty) return;

      final decoded = json.decode(cachedStr);
      if (decoded is! Map<String, dynamic>) return;

      bool matchesClaimed(dynamic item) {
        if (item is! Map) return false;
        final k = (item['taskKey'] ?? item['key'])?.toString() ?? '';
        final d = item['dateString']?.toString() ?? '';
        return claimedItems.any((c) =>
            (c['taskKey'] ?? c['key'])?.toString() == k &&
            (c['dateString']?.toString() ?? '') == d);
      }

      if (decoded['unclaimedPreviousTasks'] is List) {
        decoded['unclaimedPreviousTasks'] =
            (decoded['unclaimedPreviousTasks'] as List)
                .where((item) => !matchesClaimed(item))
                .toList();
      }
      if (decoded['data'] is Map &&
          decoded['data']['unclaimedPreviousTasks'] is List) {
        decoded['data']['unclaimedPreviousTasks'] =
            (decoded['data']['unclaimedPreviousTasks'] as List)
                .where((item) => !matchesClaimed(item))
                .toList();
      }

      await prefs.setString(cacheKey, json.encode(decoded));
    } catch (e) {
      debugPrint('DailyService: removePreviousTasksFromCache error: $e');
    }
  }

  /// 5. POST /api/daily/spin-wheel
  Future<Map<String, dynamic>> spinWheel({
    required String spinType, // 'free' | 'ad' | 'coins'
    String gameName = 'Wordix',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final todayStr = _getTodayString();
    final userId = await _getUserId();

    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$LURL/api/daily/spin-wheel');
      final body = json.encode({
        'spinType': spinType,
        'gameName': gameName,
      });

      final response = await http
          .post(url, headers: headers, body: body)
          .timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic> && decoded['success'] == true) {
          if (spinType == 'free') {
            final serverDate = _parseServerDateHeader(response.headers);
            await prefs.setString(
              'daily_last_spin_date_$userId',
              serverDate ?? todayStr,
            );
          }
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('DailyService: spinWheel backend error: $e');
    }

    if (spinType == 'free') {
      await prefs.setString('daily_last_spin_date_$userId', todayStr);
    }

    return {
      'success': false,
      'message': 'Failed to execute spin on server.',
    };
  }

  /// Parses the HTTP `date` response header into a `YYYY-MM-DD` local date string.
  String? _parseServerDateHeader(Map<String, String> headers) {
    final raw = headers['date'] ?? headers['Date'];
    if (raw == null || raw.isEmpty) return null;
    try {
      final dt = HttpDate.parse(raw).toLocal();
      final y = dt.year.toString().padLeft(4, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final d = dt.day.toString().padLeft(2, '0');
      return '$y-$m-$d';
    } catch (e) {
      debugPrint('🎡 [DailyService] _parseServerDateHeader error: $e');
      return null;
    }
  }

  /// 6. GET /api/daily/spin-status
  Future<Map<String, dynamic>?> getSpinStatus() async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$LURL/api/daily/spin-status');
      final response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final serverDate = _parseServerDateHeader(response.headers);
          decoded['_serverDate'] = serverDate;
          debugPrint(
            '🎡 [DailyService] getSpinStatus: serverDate=$serverDate, data=$decoded',
          );
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('🎡 [DailyService] getSpinStatus error: $e');
    }
    return null;
  }

  Future<void> _cacheBackendStatus(
    Map<String, dynamic> data, {
    required String userId,
    required String todayStr,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // Cache the entire decoded map for instant offline / cold-start loading
    try {
      await prefs.setString(
          'daily_status_full_cache_${userId}_$todayStr', json.encode(data));
    } catch (e) {
      debugPrint('DailyService: Error caching full status: $e');
    }

    final streak = (data['streak'] ??
        (data['data'] is Map ? data['data']['streak'] : null)) as Map<String, dynamic>?;
    if (streak != null) {
      final currentDay = (streak['currentDay'] as num?)?.toInt() ?? 1;
      final isClaimed = streak['isTodayClaimed'] == true;
      await prefs.setInt('daily_streak_current_day_$userId', currentDay);
      if (isClaimed) {
        await prefs.setString('daily_streak_claimed_date_$userId', todayStr);
      } else {
        final lastClaim = prefs.getString('daily_streak_claimed_date_$userId');
        if (lastClaim == todayStr) {
          await prefs.remove('daily_streak_claimed_date_$userId');
        }
      }
    }
  }

  Future<Map<String, dynamic>> getLocalCachedStatus() async {
    final userId = await _getUserId();
    final todayStr = _getTodayString();
    final prefs = await SharedPreferences.getInstance();

    final cachedStr =
        prefs.getString('daily_status_full_cache_${userId}_$todayStr');
    if (cachedStr != null && cachedStr.isNotEmpty) {
      try {
        final decoded = json.decode(cachedStr);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      } catch (_) {}
    }

    return _getLocalDailyStatus(todayStr, userId: userId);
  }

  Future<Map<String, dynamic>> _getLocalDailyStatus(
    String todayStr, {
    required String userId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    String cycleStart =
        prefs.getString('daily_streak_cycle_start_$userId') ?? todayStr;
    await prefs.setString('daily_streak_cycle_start_$userId', cycleStart);

    List<int> claimedDays = await _getStoredClaimedDays(prefs, userId);
    final lastClaimDate = prefs.getString('daily_streak_claimed_date_$userId');
    if (claimedDays.length >= 7 && lastClaimDate != todayStr) {
      cycleStart = todayStr;
      claimedDays = [];
      await prefs.setString('daily_streak_cycle_start_$userId', cycleStart);
      await _saveClaimedDays(prefs, userId, claimedDays);
    }

    final int unlockedDay = _computeUnlockedDay(cycleStart, todayStr);
    final List<int> claimableDays = [
      for (int d = 1; d <= unlockedDay; d++)
        if (!claimedDays.contains(d)) d
    ];
    final bool allUnlockedClaimed = claimableDays.isEmpty;

    final hasFreeSpin =
        prefs.getString('daily_last_spin_date_$userId') != todayStr;
    final adSpins =
        prefs.getInt('spin_ad_spins_today_${userId}_$todayStr') ?? 3;

    return {
      'success': true,
      'date': todayStr,
      'gameName': 'Wordix',
      'streak': {
        'currentDay': unlockedDay,
        'unlockedDay': unlockedDay,
        'claimedDays': claimedDays,
        'claimableDays': claimableDays,
        'cycleStartDate': cycleStart,
        'currentStreak': unlockedDay,
        'isTodayClaimed': allUnlockedClaimed,
        'canClaim': !allUnlockedClaimed,
        'cycle': 1,
        'totalDaysClaimed': claimedDays.length,
      },
      'rewardsCatalog': List.generate(7, (index) {
        final dayNum = index + 1;
        String status = 'locked';
        if (claimedDays.contains(dayNum)) {
          status = 'claimed';
        } else if (dayNum <= unlockedDay) {
          status = 'available';
        }
        return {
          'day': dayNum,
          'title': 'Day $dayNum',
          'coins': defaultRewardsConfig[index],
          'status': status,
        };
      }),
      'dailyTasks': defaultDailyTasks.map((t) {
        final map = Map<String, dynamic>.from(t);
        final key = map['taskKey']?.toString() ?? '';
        int localProg =
            prefs.getInt('task_progress_${userId}_${todayStr}_$key') ?? 0;
        if (key == 'word_master_duo') {
          final wordixCount = (prefs.getInt(
                      'task_progress_${userId}_${todayStr}_play_wordix') ??
                  0) +
              (prefs.getInt('task_progress_${userId}_${todayStr}_win_wordix') ??
                  0);
          final crossCount = (prefs.getInt(
                      'task_progress_${userId}_${todayStr}_play_crossword') ??
                  0) +
              (prefs.getInt(
                      'task_progress_${userId}_${todayStr}_win_crossword') ??
                  0);
          localProg = (wordixCount > 0 ? 1 : 0) + (crossCount > 0 ? 1 : 0);
        }
        final target = (map['target'] as num?)?.toInt() ?? 1;
        final cappedProg = math.min(localProg, target);
        final isTaskClaimed =
            prefs.getBool('task_claimed_${userId}_${todayStr}_$key') ?? false;
        map['progress'] = cappedProg;
        map['isCompleted'] = cappedProg >= target;
        map['isClaimed'] = isTaskClaimed;
        return map;
      }).toList(),
      'spin': {
        'hasFreeSpin': hasFreeSpin,
        'freeSpinsRemaining': hasFreeSpin ? 1 : 0,
        'adSpinsRemaining': adSpins,
        'coinSpinCost': 100,
      },
    };
  }
}
