import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../modal/leaderboard_entry.dart';
import '../widget/base_url.dart';

class LeaderboardService {
  LeaderboardService._();
  static final LeaderboardService instance = LeaderboardService._();

  Future<Map<String, String>> _buildHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'ngrok-skip-browser-warning': 'true',
    };
    if (token.isNotEmpty) {
      headers['Authorization'] = token.startsWith('Bearer ') ? token : 'Bearer $token';
      headers['token'] = token.replaceFirst('Bearer ', '');
    }
    return headers;
  }

  /// Submits the match score for Wordix Hub games.
  /// Fire-and-forget safe: never throws or blocks gameplay.
  Future<bool> submitScore({
    required String gameKey,
    required int score,
  }) async {
    if (score <= 0) {
      debugPrint('[Leaderboard] Skipped submitScore for $gameKey (score=$score)');
      return false;
    }
    try {
      final uri = Uri.parse('$LURL/api/game/submit-score');
      final headers = await _buildHeaders();
      final body = jsonEncode({
        'gameKey': gameKey,
        'mode': null,
        'score': score,
      });
      debugPrint('[Leaderboard] POST $uri | body=$body');

      final response = await http
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 6));

      debugPrint('[Leaderboard] submitScore status=${response.statusCode} | body=${response.body}');
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('[Leaderboard] submitScore error ($gameKey): $e');
      return false;
    }
  }

  /// Fetches Overall (Cumulative) leaderboard.
  Future<List<LeaderboardEntry>> fetchOverallLeaderboard({
    required String gameKey,
  }) async {
    try {
      final uri = Uri.parse('$LURL/api/leaderboard/overall?gameKey=$gameKey');
      final headers = await _buildHeaders();
      debugPrint('[Leaderboard] GET $uri');

      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 8));

      debugPrint('[Leaderboard] overall status=${response.statusCode}');
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is List) {
          final list = decoded['data'] as List;
          return List.generate(list.length, (i) {
            final item = list[i];
            if (item is Map<String, dynamic>) {
              return LeaderboardEntry.fromJson(item, fallbackRank: i + 1);
            }
            return LeaderboardEntry(rank: i + 1, displayName: 'Player', score: 0);
          });
        }
      }
    } catch (e) {
      debugPrint('[Leaderboard] fetchOverallLeaderboard error ($gameKey): $e');
    }
    return [];
  }

  /// Fetches Best Score leaderboard.
  Future<List<LeaderboardEntry>> fetchBestLeaderboard({
    required String gameKey,
  }) async {
    try {
      final uri = Uri.parse('$LURL/api/leaderboard/best?gameKey=$gameKey');
      final headers = await _buildHeaders();
      debugPrint('[Leaderboard] GET $uri');

      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 8));

      debugPrint('[Leaderboard] best status=${response.statusCode}');
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is List) {
          final list = decoded['data'] as List;
          return List.generate(list.length, (i) {
            final item = list[i];
            if (item is Map<String, dynamic>) {
              return LeaderboardEntry.fromJson(item, fallbackRank: i + 1);
            }
            return LeaderboardEntry(rank: i + 1, displayName: 'Player', score: 0);
          });
        }
      }
    } catch (e) {
      debugPrint('[Leaderboard] fetchBestLeaderboard error ($gameKey): $e');
    }
    return [];
  }
}

