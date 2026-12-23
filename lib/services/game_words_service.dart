import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../Widget/base_url.dart';

/// Fetches and caches level-wise words/clues/hints for all 4 games
/// (`wordix`, `crossword`, `scramble`, `balloon`) from `GET /api/games/levels/play`.
/// Falls back cleanly to local static data whenever cache/API is unavailable.
class GameWordsService {
  static final GameWordsService _instance = GameWordsService._internal();
  factory GameWordsService() => _instance;
  GameWordsService._internal();

  static const String _cacheKey = 'cached_game_levels_data';

  Map<String, List<Map<String, dynamic>>> _cachedData = {};
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw != null && raw.isNotEmpty) {
        _parseAndStore(jsonDecode(raw));
      }
    } catch (e) {
      debugPrint('GameWordsService init error: $e');
    }
    _initialized = true;
  }

  Future<void> fetchAndCacheLevels() async {
    await initialize();
    try {
      final uri = Uri.parse('$LURL/api/games/levels/play');
      final response = await http.get(uri).timeout(const Duration(seconds: 6));
      debugPrint(
          '📦 [GameWordsService] Full API Response (${response.statusCode}): ${response.body}',
          wrapWidth: 1024);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
          final data = decoded['data'] as Map<String, dynamic>;
          _parseAndStore(data);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_cacheKey, jsonEncode(data));
          debugPrint(
            '✅ [GameWordsService] Levels cached from API -> '
            'wordix: ${_cachedData['wordix']?.length ?? 0}, '
            'crossword: ${_cachedData['crossword']?.length ?? 0}, '
            'scramble: ${_cachedData['scramble']?.length ?? 0}, '
            'balloon: ${_cachedData['balloon']?.length ?? 0}',
          );
        }
      }
    } catch (e) {
      debugPrint('⚠️ [GameWordsService] Fetch failed (using cache/local): $e');
    }
  }

  void _parseAndStore(dynamic rawData) {
    if (rawData is! Map) return;
    final random = Random();
    final parsed = <String, List<Map<String, dynamic>>>{};
    for (final key in ['wordix', 'crossword', 'scramble', 'balloon']) {
      final list = rawData[key];
      if (list is List) {
        final items = list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        items.shuffle(random);
        parsed[key] = items;
      }
    }
    if (parsed.isNotEmpty) {
      _cachedData = parsed;
    }
  }

  /// Tracks the current deck index per sub-game so items play in random order
  /// without repeating until the full list has been used.
  final Map<String, int> _deckCursor = {};

  Map<String, dynamic>? getLevelData(String subGame, int level) {
    final list = _cachedData[subGame];
    if (list == null || list.isEmpty) return null;

    final cursor = _deckCursor[subGame] ?? 0;
    if (cursor >= list.length) {
      list.shuffle(Random());
      _deckCursor[subGame] = 1;
      return list[0];
    }

    _deckCursor[subGame] = cursor + 1;
    return list[cursor];
  }

  List<Map<String, dynamic>> getAllLevels(String subGame) {
    return _cachedData[subGame] ?? const [];
  }
}
