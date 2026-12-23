import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../widget/base_url.dart';

class GameRewardRule {
  final int winBonus;
  final int loseCoins;
  final Map<String, int> scoreRules;

  const GameRewardRule({
    required this.winBonus,
    required this.loseCoins,
    required this.scoreRules,
  });

  factory GameRewardRule.fromJson(
    Map<String, dynamic> json, {
    required GameRewardRule fallback,
  }) {
    final rawRules = json['scoreRules'];
    final Map<String, int> parsedRules = Map<String, int>.from(fallback.scoreRules);
    if (rawRules is Map) {
      rawRules.forEach((key, value) {
        if (value is num) {
          parsedRules[key.toString()] = value.toInt();
        }
      });
    }

    return GameRewardRule(
      winBonus: (json['winBonus'] as num?)?.toInt() ?? fallback.winBonus,
      loseCoins: (json['loseCoins'] as num?)?.toInt() ?? fallback.loseCoins,
      scoreRules: parsedRules,
    );
  }

  Map<String, dynamic> toJson() => {
        'winBonus': winBonus,
        'loseCoins': loseCoins,
        'scoreRules': scoreRules,
      };

  int ruleValue(String key, {int defaultValue = 10}) {
    return scoreRules[key] ?? defaultValue;
  }

  int calculateWinCoins({required int score}) {
    return winBonus + score;
  }
}

class GameRewardConfig {
  final GameRewardRule wordix;
  final GameRewardRule crossword;
  final GameRewardRule scramble;
  final GameRewardRule balloonRescue;

  const GameRewardConfig({
    required this.wordix,
    required this.crossword,
    required this.scramble,
    required this.balloonRescue,
  });

  factory GameRewardConfig.defaults() {
    return const GameRewardConfig(
      wordix: GameRewardRule(
        winBonus: 50,
        loseCoins: 15,
        scoreRules: {'wordComplete': 10},
      ),
      crossword: GameRewardRule(
        winBonus: 50,
        loseCoins: 15,
        scoreRules: {'wordComplete': 10},
      ),
      scramble: GameRewardRule(
        winBonus: 50,
        loseCoins: 15,
        scoreRules: {'wordComplete': 10},
      ),
      balloonRescue: GameRewardRule(
        winBonus: 50,
        loseCoins: 15,
        scoreRules: {'characterFound': 10},
      ),
    );
  }

  factory GameRewardConfig.fromJson(Map<String, dynamic> json) {
    final defaults = GameRewardConfig.defaults();
    return GameRewardConfig(
      wordix: json['wordix'] is Map<String, dynamic>
          ? GameRewardRule.fromJson(json['wordix'], fallback: defaults.wordix)
          : defaults.wordix,
      crossword: json['crossword'] is Map<String, dynamic>
          ? GameRewardRule.fromJson(json['crossword'], fallback: defaults.crossword)
          : defaults.crossword,
      scramble: json['scramble'] is Map<String, dynamic>
          ? GameRewardRule.fromJson(json['scramble'], fallback: defaults.scramble)
          : defaults.scramble,
      balloonRescue: json['balloon_rescue'] is Map<String, dynamic>
          ? GameRewardRule.fromJson(
              json['balloon_rescue'],
              fallback: defaults.balloonRescue,
            )
          : defaults.balloonRescue,
    );
  }

  Map<String, dynamic> toJson() => {
        'wordix': wordix.toJson(),
        'crossword': crossword.toJson(),
        'scramble': scramble.toJson(),
        'balloon_rescue': balloonRescue.toJson(),
      };
}

class GameRewardConfigService {
  GameRewardConfigService._();
  static final GameRewardConfigService instance = GameRewardConfigService._();

  static const String _cacheKey = 'wordix_game_reward_config_v1';

  GameRewardConfig _config = GameRewardConfig.defaults();
  bool _loadedFromCache = false;

  GameRewardConfig get config => _config;

  /// Loads cached config from SharedPreferences (instant, offline-safe).
  Future<void> loadCachedConfig() async {
    if (_loadedFromCache) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_cacheKey);
      if (cached != null && cached.isNotEmpty) {
        final decoded = jsonDecode(cached);
        if (decoded is Map<String, dynamic>) {
          _config = GameRewardConfig.fromJson(decoded);
          debugPrint('[RewardConfig] Loaded cached config: ${_config.toJson()}');
        }
      }
    } catch (e) {
      debugPrint('[RewardConfig] Failed to load cache: $e');
    } finally {
      _loadedFromCache = true;
    }
  }

  /// Fetches latest Wordix Hub reward config from backend with 5s timeout.
  /// Falls back to cache or hardcoded defaults if offline.
  Future<GameRewardConfig> fetchConfig() async {
    debugPrint('[RewardConfig] ▶️ fetchConfig() started');
    await loadCachedConfig();

    final uri = Uri.parse('$LURL/api/game/reward-config?gameName=wordix');
    debugPrint('[RewardConfig] 🌐 GET URL: $uri');

    try {
      debugPrint('[RewardConfig] 📡 Sending request (timeout: 5s)...');
      final response = await http.get(
        uri,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'ngrok-skip-browser-warning': 'true',
        },
      ).timeout(const Duration(seconds: 5));

      debugPrint('[RewardConfig] 📥 Status Code: ${response.statusCode}');
      debugPrint('[RewardConfig] 📥 Raw Body: ${response.body}');

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        debugPrint('[RewardConfig] 🧩 Decoded JSON success=${decoded['success']}');

        if (decoded is Map<String, dynamic> &&
            decoded['success'] == true &&
            decoded['data'] is Map<String, dynamic>) {
          final data = decoded['data'] as Map<String, dynamic>;
          _config = GameRewardConfig.fromJson(data);
          debugPrint('[RewardConfig] ✅ Parsed config: ${_config.toJson()}');

          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_cacheKey, jsonEncode(_config.toJson()));
          debugPrint('[RewardConfig] 💾 Saved config to SharedPreferences ($_cacheKey)');

          return _config;
        } else {
          debugPrint('[RewardConfig] ⚠️ Invalid JSON shape or success != true');
        }
      } else {
        debugPrint(
          '[RewardConfig] ⚠️ Non-200 response (${response.statusCode}); using cached/default config.',
        );
      }
    } catch (e, st) {
      debugPrint('[RewardConfig] ❌ Fetch failed: $e');
      debugPrint('[RewardConfig] ❌ StackTrace: $st');
      debugPrint('[RewardConfig] ↩️ Falling back to cached/default config: ${_config.toJson()}');
    }
    debugPrint('[RewardConfig] 🏁 fetchConfig() finished with: ${_config.toJson()}');
    return _config;
  }

  /// Helper: Wordix / Crossword / Scramble win reward (winBonus + words * wordComplete).
  int calculateWordWinCoins({
    required String gameName,
    required GameRewardRule rule,
    required int wordsCount,
  }) {
    final perWord = rule.ruleValue('wordComplete', defaultValue: 10);
    final score = wordsCount * perWord;
    final total = rule.calculateWinCoins(score: score);
    debugPrint(
      '[RewardConfig][$gameName] WIN | words=$wordsCount x $perWord = $score | winBonus=${rule.winBonus} | totalCoins=$total',
    );
    return total;
  }

  /// Helper: Balloon Rescue win reward (winBonus + characters * characterFound).
  int calculateBalloonWinCoins({
    required int charactersFound,
  }) {
    final rule = _config.balloonRescue;
    final perChar = rule.ruleValue('characterFound', defaultValue: 10);
    final score = charactersFound * perChar;
    final total = rule.calculateWinCoins(score: score);
    debugPrint(
      '[RewardConfig][balloon_rescue] WIN | chars=$charactersFound x $perChar = $score | winBonus=${rule.winBonus} | totalCoins=$total',
    );
    return total;
  }

  /// Helper: Lose consolation reward (fixed loseCoins from backend).
  int getLoseCoins({
    required String gameName,
    required GameRewardRule rule,
  }) {
    debugPrint(
      '[RewardConfig][$gameName] LOSE | loseCoins=${rule.loseCoins}',
    );
    return rule.loseCoins;
  }
}

