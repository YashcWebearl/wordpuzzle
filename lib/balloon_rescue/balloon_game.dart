import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:word_puzzle/db/prefs.dart';
import 'package:word_puzzle/services/daily_service.dart';
import 'package:word_puzzle/services/game_reward_config_service.dart';
import 'package:word_puzzle/services/leaderboard_service.dart';
import 'package:word_puzzle/view/ad_show.dart';
import 'package:word_puzzle/widget/app_3d_button.dart';
import 'package:word_puzzle/widget/checkinternet.dart';
import 'package:word_puzzle/widget/coin_container.dart';
import 'package:word_puzzle/widget/coin_service.dart';
import 'package:word_puzzle/widget/hint_button.dart';
import 'package:word_puzzle/widget/sound.dart';
import 'balloon_background.dart';
import 'balloon_character_widget.dart';
import 'balloon_home.dart';
import 'balloon_level_data.dart';
import 'balloon_level_service.dart';
import 'balloon_success.dart';

class BalloonGameScreen extends StatefulWidget {
  final int level;
  const BalloonGameScreen({super.key, required this.level});

  @override
  State<BalloonGameScreen> createState() => _BalloonGameScreenState();
}

class _BalloonGameScreenState extends State<BalloonGameScreen>
    with TickerProviderStateMixin {
  late BalloonPuzzle _puzzle;
  int _balloonsRemaining = 5;
  final Set<String> _revealedLetters = {};
  final Set<int> _revealedSlotIndices = {};
  final Set<int> _landingPopSlots = {};
  final Set<int> _usedTileIndices = {};
  final Set<int> _wrongTileIndices = {};
  final List<_FlyingBalloonTileData> _flyingTiles = [];
  final Map<int, GlobalKey> _tileKeys = {};
  final Map<int, GlobalKey> _slotKeys = {};

  String _boyExpression = 'idle';
  bool _isGameOver = false;
  int _pendingVisualCoins = 0;
  int? _shakingTileIndex;

  // Praise & Combo Streak System
  int _correctStreak = 0;
  String? _praiseText;
  late final AnimationController _praiseController;
  late final Animation<double> _praiseScaleAnimation;
  late final Animation<double> _praiseOpacityAnimation;

  // Danger Warning Pulse (Triggered when only 1 balloon remains!)
  late final AnimationController _dangerPulseController;

  // Confetti Shower Overlay on Victory Lift-Off
  bool _showConfetti = false;
  late final AnimationController _confettiController;
  final List<_BalloonConfettiParticle> _confettiParticles = [];

  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    AudioHelper().initialize();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _dangerPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );

    _praiseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _praiseScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 1.25)
            .chain(CurveTween(curve: Curves.easeOutQuad)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.25, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutQuad)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 30,
      ),
    ]).animate(_praiseController);
    _praiseOpacityAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(_praiseController);

    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..addListener(() {
        if (_showConfetti) {
          setState(() {
            for (final p in _confettiParticles) {
              p.update();
            }
          });
        }
      });

    _loadPuzzle();
  }

  void _loadPuzzle() {
    DailyService().updateTaskProgress(
      taskKey: 'play_balloon',
      gameName: 'balloon',
    );
    _puzzle = BalloonLevelData.getPuzzleForLevel(widget.level);
    _balloonsRemaining = 5;
    _revealedLetters.clear();
    _revealedSlotIndices.clear();
    _landingPopSlots.clear();
    _usedTileIndices.clear();
    _wrongTileIndices.clear();
    _flyingTiles.clear();
    _tileKeys.clear();
    _slotKeys.clear();
    _correctStreak = 0;
    _showConfetti = false;
    _confettiParticles.clear();
    if (mounted) {
      _dangerPulseController.stop();
      _dangerPulseController.reset();
      _praiseController.stop();
      _praiseController.reset();
      _praiseText = null;
      _shakeController.stop();
      _shakeController.reset();
      _shakingTileIndex = null;
      _confettiController.stop();
      _confettiController.reset();
    }
    _boyExpression = 'idle';
    _isGameOver = false;
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _dangerPulseController.dispose();
    _praiseController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  void _onTileTapped(int index) async {
    if (_isGameOver || _usedTileIndices.contains(index)) return;

    final tappedLetter = _puzzle.letterPool[index].toUpperCase();
    final targetWord = _puzzle.word.toUpperCase();
    final chars = targetWord.split('');

    // Find the next unrevealed slot that matches this letter and is not already being targeted
    int? targetSlotIndex;
    for (int s = 0; s < chars.length; s++) {
      if (chars[s] == tappedLetter && !_revealedSlotIndices.contains(s)) {
        final isAlreadyFlyingToThis =
            _flyingTiles.any((f) => f.targetSlotIndex == s);
        if (!isAlreadyFlyingToThis) {
          targetSlotIndex = s;
          break;
        }
      }
    }

    if (targetSlotIndex != null) {
      // ✅ CORRECT LETTER GUESS -> Launch gorgeous flying animation to the top slot!
      HapticFeedback.mediumImpact();
      AudioHelper().playBalloonFly();

      // Combo / Streak escalation
      _correctStreak++;
      if (_correctStreak >= 2) {
        _praiseText = _correctStreak == 2
            ? 'NICE! ✨'
            : (_correctStreak == 3
                ? 'GREAT! 🌟'
                : (_correctStreak == 4 ? 'AMAZING! 🔥' : 'PERFECT! 💎'));
        _praiseController.forward(from: 0.0);
      }
      // Always play sweet baby happy sound on every correct letter!
      AudioHelper().playBalloonLetterHappy();

      setState(() {
        _usedTileIndices.add(index);
        _boyExpression = 'happy';
      });

      // Spawn the flying tile in the next frame after layout
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _spawnFlyingTile(
          tileIndex: index,
          slotIndex: targetSlotIndex!,
          letter: tappedLetter,
        );
      });

      // Reset expression after delay
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted && _boyExpression == 'happy' && !_isGameOver) {
          setState(() => _boyExpression = 'idle');
        }
      });
    } else {
      // ❌ WRONG LETTER GUESS: POP 1 BALLOON!
      _correctStreak = 0;
      _praiseController.reset();

      HapticFeedback.mediumImpact();
      AudioHelper().playBalloonBurst();
      AudioHelper().playBalloonWrong();

      final newBalloons = (_balloonsRemaining - 1).clamp(0, 5);

      setState(() {
        _usedTileIndices.add(index);
        _wrongTileIndices.add(index);
        _balloonsRemaining = newBalloons;
        _boyExpression = 'shocked';
        _shakingTileIndex = index;
      });

      _shakeController.forward(from: 0.0);

      // Danger pulse when down to only 1 final balloon!
      if (newBalloons == 1) {
        _dangerPulseController.repeat(reverse: true);
        HapticFeedback.lightImpact();
      } else {
        _dangerPulseController.stop();
        _dangerPulseController.reset();
      }

      // Reset expression after reaction
      Future.delayed(const Duration(milliseconds: 1400), () {
        if (mounted && _boyExpression == 'shocked' && !_isGameOver) {
          setState(() {
            _boyExpression = _balloonsRemaining <= 2 ? 'shocked' : 'idle';
            _shakingTileIndex = null;
          });
        }
      });

      // Check if all 5 balloons are popped
      if (_balloonsRemaining <= 0) {
        _dangerPulseController.stop();
        _dangerPulseController.reset();
        _handleDefeat();
      }
    }
  }

  void _spawnFlyingTile({
    required int tileIndex,
    required int slotIndex,
    required String letter,
  }) {
    if (!mounted) return;
    final tileBox =
        _tileKeys[tileIndex]?.currentContext?.findRenderObject() as RenderBox?;
    final slotBox =
        _slotKeys[slotIndex]?.currentContext?.findRenderObject() as RenderBox?;

    if (tileBox == null ||
        !tileBox.attached ||
        slotBox == null ||
        !slotBox.attached) {
      // Fallback: reveal immediately if positions cannot be resolved
      _onFlyingTileArrived(slotIndex, letter);
      return;
    }

    final startOffset = tileBox.localToGlobal(Offset.zero);
    final endOffset = slotBox.localToGlobal(Offset.zero);
    final tileSize = tileBox.size;
    final slotSize = slotBox.size;

    final flyingTile = _FlyingBalloonTileData(
      key: UniqueKey(),
      letter: letter,
      startOffset: startOffset,
      endOffset: endOffset,
      startWidth: tileSize.width,
      startHeight: tileSize.height,
      endWidth: slotSize.width,
      endHeight: slotSize.height,
      targetSlotIndex: slotIndex,
    );

    setState(() {
      _flyingTiles.add(flyingTile);
    });
  }

  void _onFlyingTileArrived(int slotIndex, String letter) {
    if (!mounted) return;

    AudioHelper().playBalloonPop(_revealedSlotIndices.length);
    HapticFeedback.lightImpact();

    setState(() {
      _revealedSlotIndices.add(slotIndex);
      _revealedLetters.add(letter);
      _landingPopSlots.add(slotIndex);
      _flyingTiles.removeWhere((t) => t.targetSlotIndex == slotIndex);
    });

    // Remove landing pop state after 280ms
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted) {
        setState(() {
          _landingPopSlots.remove(slotIndex);
        });
      }
    });

    // Check if ALL slots in the word are revealed
    if (_revealedSlotIndices.length >= _puzzle.word.length) {
      _handleVictory();
    }
  }

  Future<void> _handleVictory() async {
    _isGameOver = true;
    _dangerPulseController.stop();
    _dangerPulseController.reset();

    setState(() {
      _boyExpression = 'win';
      _showConfetti = true;
      _initConfetti();
    });

    _confettiController.forward(from: 0.0);
    AudioHelper().playBalloonTakeoff();
    HapticFeedback.heavyImpact();

    final bool isOnline = await hasInternetConnection();
    final int rewardCoins = isOnline
        ? GameRewardConfigService.instance.calculateBalloonWinCoins(
            charactersFound: _revealedSlotIndices.length,
          )
        : 0;

    // Credit coins and save level immediately before delay/Ad so early exit never loses progress
    if (mounted) {
      setState(() => _pendingVisualCoins = rewardCoins);
    }
    if (isOnline) {
      Provider.of<CoinProvider>(context, listen: false)
          .addCoins(rewardCoins, isWinner: false, instant: true);
      final int winScore = _revealedSlotIndices.length *
          GameRewardConfigService.instance.config.balloonRescue
              .ruleValue('characterFound', defaultValue: 10);
      LeaderboardService.instance.submitScore(
        gameKey: 'balloon_rescue',
        score: winScore,
      );
      DailyService().updateTaskProgress(
        taskKey: 'win_balloon',
        gameName: 'balloon',
        showSnackbar: false,
      );
    } else {
      Fluttertoast.showToast(
        msg: "Offline mode: No coins or daily progress earned.",
      );
    }
    final stars =
        _balloonsRemaining >= 4 ? 3 : (_balloonsRemaining >= 2 ? 2 : 1);
    BalloonLevelService.completeLevel(widget.level, stars: stars);

    // 1400ms delay: Boy waves happily, shoots UP into the stratosphere, confetti rains!
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AdPlaybackPage(
            isRewardAd: false,
            onAdComplete: () {
              if (!mounted) return;
              if (isOnline) {
                DailyService().notifyIfCompleted('win_balloon');
              }
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => BalloonSuccessScreen(
                    isWin: true,
                    level: widget.level,
                    coinsEarned: rewardCoins,
                    word: _puzzle.word,
                    balloonsLeft: _balloonsRemaining,
                    alreadyCredited: true,
                  ),
                ),
              );
            },
          ),
        ),
      );
    });
  }

  void _initConfetti() {
    _confettiParticles.clear();
    final random = math.Random();
    final colors = [
      const Color(0xFFFF2A6D), // Vibrant Neon Pink
      const Color(0xFF05D9E8), // Electric Cyan
      const Color(0xFFFFD166), // Golden Yellow
      const Color(0xFF06D6A0), // Emerald Green
      const Color(0xFFB185DB), // Pastel Purple
      const Color(0xFFFF9F1C), // Bright Orange
      Colors.white,
    ];
    for (int i = 0; i < 55; i++) {
      _confettiParticles.add(_BalloonConfettiParticle(
        x: random.nextDouble(),
        y: -0.1 - (random.nextDouble() * 0.4),
        vx: (random.nextDouble() - 0.5) * 0.015,
        vy: 0.007 + random.nextDouble() * 0.014,
        rotation: random.nextDouble() * 2 * math.pi,
        rotationSpeed: (random.nextDouble() - 0.5) * 0.15,
        size: 7.0 + random.nextDouble() * 9.0,
        color: colors[random.nextInt(colors.length)],
        isCircle: random.nextBool(),
      ));
    }
  }

  void _handleDefeat() {
    _isGameOver = true;
    setState(() => _boyExpression = 'defeat');
    AudioHelper().playBalloonFall();

    // Give time for 5th balloon burst + comic pause + plummeting straight down off-screen
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      _showGameOverDialog();
    });
  }

  Future<void> _showGameOverDialog() async {
    final bool isOnline = await hasInternetConnection();
    if (!mounted) return;
    final int loseCoins = isOnline
        ? GameRewardConfigService.instance.getLoseCoins(
            gameName: 'balloon_rescue',
            rule: GameRewardConfigService.instance.config.balloonRescue,
          )
        : 0;

    if (isOnline) {
      if (loseCoins > 0) {
        Provider.of<CoinProvider>(context, listen: false)
            .addCoins(loseCoins, isWinner: false, instant: true);
      }
      final int loseScore = _revealedSlotIndices.length *
          GameRewardConfigService.instance.config.balloonRescue
              .ruleValue('characterFound', defaultValue: 10);
      LeaderboardService.instance.submitScore(
        gameKey: 'balloon_rescue',
        score: loseScore,
      );
    } else {
      Fluttertoast.showToast(
        msg: "Offline mode: No coins or score saved.",
      );
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AdPlaybackPage(
          isRewardAd: false,
          onAdComplete: () {
            if (!mounted) return;
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => BalloonSuccessScreen(
                  isWin: false,
                  loseReason: 'ALL BALLOONS POPPED!',
                  level: widget.level,
                  coinsEarned: loseCoins,
                  word: _puzzle.word,
                  balloonsLeft: 0,
                  alreadyCredited: true,
                ),
              ),
            );
          },
        ),
      ),
    );
    return;
    bool isRetrying = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            final double screenWidth = MediaQuery.sizeOf(context).width;
            final double screenHeight = MediaQuery.sizeOf(context).height;
            final bool isNarrow = screenWidth < 360;
            final bool isShort = screenHeight < 560;
            final bool stackButtons = screenWidth < 340;
            final double artSize = isShort ? 105.0 : (isNarrow ? 130.0 : 170.0);

            final giveUpBtn = App3DButton.amber(
              text: 'GIVE UP',
              height: 46,
              fontSize: 14,
              width: double.infinity,
              onPressed: isRetrying
                  ? null
                  : () async {
                      Navigator.pop(dialogContext);
                      final bool isOnline = await hasInternetConnection();
                      if (!mounted) return;
                      final int loseCoins = isOnline
                          ? GameRewardConfigService.instance.getLoseCoins(
                              gameName: 'balloon_rescue',
                              rule: GameRewardConfigService
                                  .instance.config.balloonRescue,
                            )
                          : 0;
                      if (isOnline && loseCoins > 0) {
                        Provider.of<CoinProvider>(context, listen: false)
                            .addCoins(loseCoins, isWinner: false, instant: true);
                        final int loseScore = _revealedSlotIndices.length *
                            GameRewardConfigService.instance.config.balloonRescue
                                .ruleValue('characterFound', defaultValue: 10);
                        LeaderboardService.instance.submitScore(
                          gameKey: 'balloon_rescue',
                          score: loseScore,
                        );
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AdPlaybackPage(
                            isRewardAd: false,
                            onAdComplete: () {
                              if (!mounted) return;
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => BalloonSuccessScreen(
                                    isWin: false,
                                    level: widget.level,
                                    coinsEarned: loseCoins,
                                    word: _puzzle.word,
                                    balloonsLeft: 0,
                                    alreadyCredited: true,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
            );

            final retryBtn = App3DButton.green(
              text: 'RETRY',
              height: 46,
              fontSize: 14,
              width: double.infinity,
              isLoading: isRetrying,
              onPressed: isRetrying
                  ? null
                  : () async {
                      final coinProvider = Provider.of<CoinProvider>(
                        context,
                        listen: false,
                      );
                      setDialogState(() => isRetrying = true);

                      try {
                        final connectivity =
                            await Connectivity().checkConnectivity();
                        if (connectivity.contains(ConnectivityResult.none)) {
                          Fluttertoast.showToast(msg: "You're offline");
                          setDialogState(() => isRetrying = false);
                          return;
                        }

                        if (coinProvider.coins < 4) {
                          setDialogState(() => isRetrying = false);
                          _showInsufficientCoinsDialog();
                          return;
                        }

                        // Submit partial score only (no loseCoins on Retry)
                        final int retryScore = _revealedSlotIndices.length *
                            GameRewardConfigService
                                .instance.config.balloonRescue
                                .ruleValue('characterFound', defaultValue: 10);
                        LeaderboardService.instance.submitScore(
                          gameKey: 'balloon_rescue',
                          score: retryScore,
                        );

                        await Future.delayed(const Duration(milliseconds: 350));
                        await coinProvider.undoCoins(4);
                        AudioHelper().playMoneySound();
                        Fluttertoast.showToast(
                          msg: "4 coins deducted to retry",
                        );

                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        setState(() {
                          _loadPuzzle();
                        });
                      } catch (e) {
                        if (dialogContext.mounted) {
                          setDialogState(() => isRetrying = false);
                        }
                      }
                    },
            );

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: EdgeInsets.symmetric(
                horizontal: isNarrow ? 16 : 24,
                vertical: 20,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      padding: EdgeInsets.all(isNarrow ? 18 : 26),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                "OUT OF LIVES!",
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: isNarrow ? 21 : 24,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            SizedBox(height: isShort ? 10 : 16),
                            Image.asset(
                              'assets/out_of_moves.png',
                              width: artSize,
                              height: artSize,
                              fit: BoxFit.contain,
                            ),
                            SizedBox(height: isShort ? 8 : 12),
                            Text(
                              "All balloons popped! Would you like to try again?",
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: isNarrow ? 13.5 : 15,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            SizedBox(height: isShort ? 16 : 24),
                            if (stackButtons) ...[
                              retryBtn,
                              const SizedBox(height: 10),
                              giveUpBtn,
                            ] else
                              Row(
                                children: [
                                  Expanded(child: giveUpBtn),
                                  const SizedBox(width: 12),
                                  Expanded(child: retryBtn),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _addExtraBalloon({bool useCoins = true}) async {
    if (_isGameOver) return;
    if (_balloonsRemaining >= 5) {
      Fluttertoast.showToast(msg: "All 5 balloons are already intact!");
      return;
    }

    final coinProvider = Provider.of<CoinProvider>(context, listen: false);
    if (useCoins && coinProvider.coins < 10) {
      _showInsufficientCoinsDialog();
      return;
    }

    if (useCoins) {
      await coinProvider.undoCoins(10);
      AudioHelper().playMoneySound();
    }
    HapticFeedback.mediumImpact();
    AudioHelper().playBalloonInflate();

    setState(() {
      _balloonsRemaining = (_balloonsRemaining + 1).clamp(1, 5);
      _boyExpression = 'happy';
    });
    AudioHelper().playBalloonGiggle();

    if (_balloonsRemaining > 1) {
      _dangerPulseController.stop();
      _dangerPulseController.reset();
    }

    Fluttertoast.showToast(msg: "+1 Balloon life restored! 🎈");
  }

  void _useHint({bool useCoins = true}) async {
    if (_isGameOver) return;

    // Find first unrevealed slot in the word
    int? unrevealedSlotIndex;
    final chars = _puzzle.word.split('');
    for (int i = 0; i < chars.length; i++) {
      if (!_revealedSlotIndices.contains(i)) {
        unrevealedSlotIndex = i;
        break;
      }
    }

    if (unrevealedSlotIndex == null) {
      Fluttertoast.showToast(msg: "All letters already solved!");
      return;
    }

    final unrevealed = chars[unrevealedSlotIndex];

    final coinProvider = Provider.of<CoinProvider>(context, listen: false);
    if (useCoins && coinProvider.coins < 10) {
      _showInsufficientCoinsDialog();
      return;
    }

    if (useCoins) {
      await coinProvider.undoCoins(10);
      AudioHelper().playHintSound();
    }
    DailyService().updateTaskProgress(
      taskKey: 'use_hint',
      gameName: 'balloon',
    );
    HapticFeedback.mediumImpact();

    // Find and auto-tap the tile containing this letter
    int tileIndex = -1;
    for (int i = 0; i < _puzzle.letterPool.length; i++) {
      if (!_usedTileIndices.contains(i) &&
          _puzzle.letterPool[i] == unrevealed) {
        tileIndex = i;
        break;
      }
    }

    if (tileIndex != -1) {
      _onTileTapped(tileIndex);
    } else {
      _onFlyingTileArrived(unrevealedSlotIndex, unrevealed);
    }
    Fluttertoast.showToast(
      msg: useCoins ? "Hint Revealed! -10 coins" : "Hint Revealed!",
    );
  }

  void _showPauseDialog() {
    if (_isGameOver) return;

    AudioHelper().playButtonSound();
    HapticFeedback.lightImpact();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final double screenWidth = MediaQuery.sizeOf(ctx).width;
        final bool isNarrow = screenWidth < 360;
        final bool stackButtons = screenWidth < 340;

        final resumeBtn = App3DButton.green(
          text: 'RESUME',
          height: 44,
          fontSize: 14,
          width: double.infinity,
          borderRadius: 22.0,
          onPressed: () => Navigator.pop(ctx),
        );

        final menuBtn = App3DButton(
          text: 'MENU',
          height: 44,
          fontSize: 14,
          width: double.infinity,
          borderRadius: 22.0,
          gradientColors: const [
            Color(0xFFFF5252),
            Color(0xFFC62828),
          ],
          shadowColor: const Color(0xFF8E0000),
          glowColor: const Color(0xFFFF5252),
          onPressed: () {
            Navigator.pop(ctx);
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => const BalloonHomeScreen(),
              ),
            );
          },
        );

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 16 : 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  padding: EdgeInsets.all(isNarrow ? 20 : 26),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F3057).withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Pause Icon Header
                        Container(
                          width: isNarrow ? 48 : 56,
                          height: isNarrow ? 48 : 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFF00E5FF), Color(0xFF0091EA)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF00E5FF)
                                    .withValues(alpha: 0.5),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.pause_rounded,
                            color: Colors.white,
                            size: isNarrow ? 28 : 32,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'PAUSE GAME',
                            maxLines: 1,
                            style: GoogleFonts.fredoka(
                              fontSize: isNarrow ? 21 : 24,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Do you want to continue playing or exit to menu?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: isNarrow ? 13 : 14,
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (stackButtons) ...[
                          resumeBtn,
                          const SizedBox(height: 10),
                          menuBtn,
                        ] else
                          Row(
                            children: [
                              Expanded(child: resumeBtn),
                              const SizedBox(width: 12),
                              Expanded(child: menuBtn),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showConfirmationDialog(String actionType, VoidCallback onConfirm) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) {
        final double screenWidth = MediaQuery.sizeOf(dialogCtx).width;
        final bool isNarrow = screenWidth < 360;
        final bool stackButtons = screenWidth < 340;

        final coinsBtn = App3DButton.amber(
          text: '10 COINS',
          height: 46,
          fontSize: 13,
          width: double.infinity,
          onPressed: () {
            Navigator.pop(dialogCtx);
            onConfirm();
          },
        );

        final watchAdBtn = App3DButton.cyan(
          text: 'WATCH AD',
          height: 46,
          fontSize: 13,
          width: double.infinity,
          onPressed: () {
            Navigator.pop(dialogCtx);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AdPlaybackPage(
                  isRewardAd: true,
                  onAdComplete: () {
                    if (actionType == 'extra_life') {
                      _addExtraBalloon(useCoins: false);
                    } else {
                      _useHint(useCoins: false);
                    }
                  },
                ),
              ),
            );
          },
        );

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 16 : 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  padding: EdgeInsets.all(isNarrow ? 20 : 24),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                      width: 1.5,
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            actionType == 'extra_life'
                                ? 'EXTRA LIFE'
                                : 'GET HINT',
                            maxLines: 1,
                            style: GoogleFonts.fredoka(
                              fontSize: isNarrow ? 21 : 24,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        SizedBox(height: isNarrow ? 12 : 14),
                        Text(
                          actionType == 'extra_life'
                              ? 'Use 10 coins or watch an ad to restore 1 balloon life.'
                              : 'Use 10 coins or watch an ad to reveal a letter.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isNarrow ? 14 : 15,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                        SizedBox(height: isNarrow ? 20 : 26),
                        if (stackButtons) ...[
                          coinsBtn,
                          const SizedBox(height: 10),
                          watchAdBtn,
                        ] else
                          Row(
                            children: [
                              Expanded(child: coinsBtn),
                              const SizedBox(width: 12),
                              Expanded(child: watchAdBtn),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showInsufficientCoinsDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        final bool isNarrow = MediaQuery.sizeOf(ctx).width < 360;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 16 : 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  padding: EdgeInsets.all(isNarrow ? 20 : 28),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                      width: 1.5,
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'NOT ENOUGH COINS',
                            maxLines: 1,
                            style: GoogleFonts.fredoka(
                              fontSize: isNarrow ? 18 : 20,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'You need at least 10 coins or you can watch an ad.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isNarrow ? 13 : 14,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 20),
                        App3DButton.cyan(
                          text: 'OK',
                          height: 44,
                          width: 120,
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _showPauseDialog();
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            BalloonSkyBackground(
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 550),
                    child: Column(
                      children: [
                        // 1. Top Bar
                        _buildTopBar(),

                        const SizedBox(height: 6),

                        // 2. Category & Emoji Badge
                        _buildCategoryBadge(),

                        const SizedBox(height: 10),

                        // 3. Word Slots (e.g. [ G ] [ _ ] [ _ ] [ _ ])
                        _buildWordSlots(),

                        // 4. Center Area: Floating Boy with 5 Balloons
                        Expanded(
                          child: ClipRect(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: BalloonCharacterWidget(
                                    balloonsRemaining: _balloonsRemaining,
                                    expression: _boyExpression,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 5. Balloon Lives Indicator Pill
                        _buildLivesPill(),

                        const SizedBox(height: 10),

                        // 6. Bottom: The 10 or 12 Big 3D Letter Tiles
                        _buildLetterTileGrid(),

                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Danger Vignette Pulsing Warning (When only 1 balloon remains!)
            if (_balloonsRemaining == 1)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _dangerPulseController,
                    builder: (context, _) {
                      final val = _dangerPulseController.value;
                      return Container(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment.center,
                            radius: 1.0,
                            colors: [
                              Colors.transparent,
                              Colors.red.withValues(alpha: 0.08 + (val * 0.32)),
                            ],
                            stops: const [0.45, 1.0],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

            // 7. Flying Letter Tiles Overlay Layer
            ..._flyingTiles.map((data) => _FlyingTileWidget(
                  key: data.key,
                  data: data,
                  onArrived: () =>
                      _onFlyingTileArrived(data.targetSlotIndex, data.letter),
                )),

            // Combo & Praise Popup Badge
            if (_praiseText != null)
              Positioned(
                top: MediaQuery.of(context).size.height * 0.28,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _praiseController,
                      builder: (context, _) {
                        return Opacity(
                          opacity:
                              _praiseOpacityAnimation.value.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: _praiseScaleAnimation.value,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFFB703),
                                    Color(0xFFFB8500),
                                    Color(0xFFFF007A),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFFB703)
                                        .withValues(alpha: 0.8),
                                    blurRadius: 20,
                                    spreadRadius: 3,
                                  ),
                                  const BoxShadow(
                                    color: Colors.black38,
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Text(
                                _praiseText!,
                                style: GoogleFonts.fredoka(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 1.5,
                                  shadows: const [
                                    Shadow(
                                      color: Colors.black45,
                                      offset: Offset(1, 2),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),

            // Confetti Shower Layer on Victory
            if (_showConfetti)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _ConfettiPainter(particles: _confettiParticles),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final bool isUltraNarrow = screenWidth < 310;
    final bool isNarrowTop = screenWidth < 380;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isUltraNarrow ? 8.0 : (isNarrowTop ? 10.0 : 16.0),
        vertical: 6.0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: 3D Back (+ Level on wider screens)
          App3DButton(
            height: isUltraNarrow ? 34 : (isNarrowTop ? 38 : 44),
            borderRadius: 22.0,
            depth: 3.5,
            gradientColors: const [
              Color(0xFF0F3057),
              Color(0xFF00587A),
            ],
            shadowColor: const Color(0xFF002238),
            glowColor: const Color(0xFF00E5FF),
            onPressed: _showPauseDialog,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isNarrowTop ? 9 : 12,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                    size: isNarrowTop ? 18.0 : 20.0,
                  ),
                  if (!isNarrowTop) ...[
                    const SizedBox(width: 6.0),
                    Text(
                      'Level ${widget.level}',
                      style: GoogleFonts.fredoka(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          SizedBox(width: isUltraNarrow ? 4 : 8),

          // Center: Coin balance
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Transform.scale(
                  scale: isUltraNarrow ? 0.80 : (isNarrowTop ? 0.90 : 1.0),
                  child: CoinBalanceWidget(
                    pendingVisualCoins: _pendingVisualCoins,
                  ),
                ),
              ),
            ),
          ),

          SizedBox(width: isUltraNarrow ? 4 : 8),

          // Right: Hint and Extra Life Buttons
          Align(
            alignment: Alignment.centerRight,
            widthFactor: isUltraNarrow ? 0.74 : (isNarrowTop ? 0.86 : 1.0),
            child: Transform.scale(
              scale: isUltraNarrow ? 0.74 : (isNarrowTop ? 0.86 : 1.0),
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomHintButton(
                    icon: Icons.lightbulb_outline,
                    value: 10,
                    showCoin: true,
                    onPressed: () => _showConfirmationDialog(
                      'hint',
                      () => _useHint(),
                    ),
                  ),
                  SizedBox(width: isNarrowTop ? 6.0 : 8.0),
                  CustomHintButton(
                    icon: Icons.favorite_rounded,
                    value: 10,
                    showCoin: true,
                    onPressed: () => _showConfirmationDialog(
                      'extra_life',
                      () => _addExtraBalloon(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBadge() {
    final bool isNarrow = MediaQuery.sizeOf(context).width < 360;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: isNarrow ? 12 : 16),
      padding: EdgeInsets.symmetric(horizontal: isNarrow ? 12 : 16, vertical: 6),
      constraints: const BoxConstraints(maxWidth: 320),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF00E5FF).withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
            blurRadius: 10,
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_puzzle.emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Text(
              '${_puzzle.category} • ${_puzzle.word.length} LETTERS',
              style: GoogleFonts.fredoka(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWordSlots() {
    final chars = _puzzle.word.split('');
    final screenW = math.min(MediaQuery.sizeOf(context).width, 550.0);
    // Dynamically calculate slot dimensions so 3 to 8 letter words fit neatly on a single row
    const horizontalPadding = 32.0;
    final availableW = screenW - horizontalPadding;
    final spacing = chars.length >= 7 ? 6.0 : (chars.length >= 6 ? 7.0 : 8.0);
    final totalSpacing = spacing * (chars.length - 1);
    final slotW = math.min(
        52.0, math.max(34.0, (availableW - totalSpacing) / chars.length));
    final slotH = (slotW * 1.08).clamp(42.0, 56.0);
    final fontSize = (slotW * 0.50).clamp(18.0, 26.0);

    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: chars.asMap().entries.map((entry) {
              final slotIdx = entry.key;
              final char = entry.value;
              final isRevealed = _revealedSlotIndices.contains(slotIdx);
              final isLanding = _landingPopSlots.contains(slotIdx);

              return Padding(
                padding: EdgeInsets.symmetric(horizontal: spacing / 2),
                child: AnimatedScale(
                  scale: isLanding ? 1.20 : 1.0,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    key: _slotKeys.putIfAbsent(slotIdx, () => GlobalKey()),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutBack,
                    width: slotW,
                    height: slotH,
                    decoration: BoxDecoration(
                      gradient: isRevealed
                          ? const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xFF69F0AE),
                                Color(0xFF00E676),
                                Color(0xFF00C853),
                              ],
                            )
                          : LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.35),
                                Colors.black.withValues(alpha: 0.50),
                              ],
                            ),
                      borderRadius: BorderRadius.circular(slotW * 0.26),
                      border: Border.all(
                        color: isRevealed
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.35),
                        width: isRevealed ? 2.5 : 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isRevealed
                              ? const Color(0xFF00E676).withValues(alpha: 0.5)
                              : Colors.black.withValues(alpha: 0.25),
                          blurRadius: isRevealed ? 12 : 4,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        isRevealed ? char : '',
                        style: GoogleFonts.fredoka(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w900,
                          color: isRevealed
                              ? const Color(0xFF052B17)
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ));
  }

  Widget _buildLivesPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: List.generate(5, (idx) {
              final active = idx < _balloonsRemaining;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  active ? '🎈' : '💥',
                  style: TextStyle(
                    fontSize: 16,
                    color: active ? Colors.white : Colors.white24,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(width: 8),
          Text(
            '$_balloonsRemaining / 5 LIVES',
            style: GoogleFonts.fredoka(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLetterTileGrid() {
    final pool = _puzzle.letterPool;
    final List<List<String>> rows = [];

    // Split into 3 clean, balanced rows to prevent any horizontal overflow on any screen
    if (pool.length == 12) {
      rows.add(pool.sublist(0, 4));
      rows.add(pool.sublist(4, 8));
      rows.add(pool.sublist(8, 12));
    } else if (pool.length == 10) {
      rows.add(pool.sublist(0, 4));
      rows.add(pool.sublist(4, 7));
      rows.add(pool.sublist(7, 10));
    } else {
      final chunkSize = (pool.length / 3).ceil();
      for (int i = 0; i < pool.length; i += chunkSize) {
        rows.add(pool.sublist(i, math.min(i + chunkSize, pool.length)));
      }
    }

    int startIndex = 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: rows.map((rowLetters) {
          final sIndex = startIndex;
          startIndex += rowLetters.length;
          return Padding(
            padding: const EdgeInsets.only(bottom: 7.0),
            child: _buildLetterRow(rowLetters, startIndex: sIndex),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildLetterRow(List<String> letters, {required int startIndex}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(letters.length, (colIdx) {
        final actualIndex = startIndex + colIdx;
        final letter = letters[colIdx];
        final isUsed = _usedTileIndices.contains(actualIndex);
        final isWrong = _wrongTileIndices.contains(actualIndex);
        final isCorrect = isUsed && !isWrong;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3.5),
          child: _build3DLetterTile(
            letter: letter,
            index: actualIndex,
            isUsed: isUsed,
            isWrong: isWrong,
            isCorrect: isCorrect,
          ),
        );
      }),
    );
  }

  Widget _build3DLetterTile({
    required String letter,
    required int index,
    required bool isUsed,
    required bool isWrong,
    required bool isCorrect,
  }) {
    final screenW = math.min(MediaQuery.sizeOf(context).width, 550.0);
    // With 4 items per row maximum, tiles fit comfortably on any screen width
    final maxAllowedW = (screenW - 56) / 4.0;
    final tileSize = math.min(48.0, math.max(28.0, maxAllowedW - 7.0));

    // Colors according to state
    Color topColor;
    Color highlightColor;
    Color shadowColor;
    Color textColor;

    if (isCorrect) {
      topColor = const Color(0xFF00E676);
      highlightColor = const Color(0xFF69F0AE);
      shadowColor = const Color(0xFF00C853);
      textColor = const Color(0xFF00331A);
    } else if (isWrong) {
      topColor = const Color(0xFF757575);
      highlightColor = const Color(0xFF9E9E9E);
      shadowColor = const Color(0xFF424242);
      textColor = Colors.white54;
    } else {
      // Chunky Amber/Orange 3D Tile
      topColor = const Color(0xFFFF9100);
      highlightColor = const Color(0xFFFFD54F);
      shadowColor = const Color(0xFFE65100);
      textColor = Colors.white;
    }

    final isShaking = _shakingTileIndex == index;

    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        double shakeX = 0.0;
        if (isShaking && _shakeController.isAnimating) {
          shakeX = math.sin(_shakeController.value * math.pi * 6) * 6.0;
        }

        return Transform.translate(
          offset: Offset(shakeX, 0),
          child: SizedBox(
            key: _tileKeys.putIfAbsent(index, () => GlobalKey()),
            width: tileSize,
            height: tileSize * 1.12,
            child: App3DButton(
              width: tileSize,
              height: tileSize * 1.12,
              borderRadius: 14,
              color: topColor,
              topHighlightColor: highlightColor,
              shadowColor: shadowColor,
              onPressed: isUsed ? null : () => _onTileTapped(index),
              child: Text(
                letter,
                style: GoogleFonts.fredoka(
                  fontSize: tileSize * 0.48,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      offset: const Offset(0, 1.5),
                      blurRadius: 1.5,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Data model for flying letters
class _FlyingBalloonTileData {
  final Key key;
  final String letter;
  final Offset startOffset;
  final Offset endOffset;
  final double startWidth;
  final double startHeight;
  final double endWidth;
  final double endHeight;
  final int targetSlotIndex;

  _FlyingBalloonTileData({
    required this.key,
    required this.letter,
    required this.startOffset,
    required this.endOffset,
    required this.startWidth,
    required this.startHeight,
    required this.endWidth,
    required this.endHeight,
    required this.targetSlotIndex,
  });
}

/// Smooth parabolic flying tile animation from bottom tile to top slot
class _FlyingTileWidget extends StatefulWidget {
  final _FlyingBalloonTileData data;
  final VoidCallback onArrived;

  const _FlyingTileWidget({
    super.key,
    required this.data,
    required this.onArrived,
  });

  @override
  State<_FlyingTileWidget> createState() => _FlyingTileWidgetState();
}

class _FlyingTileWidgetState extends State<_FlyingTileWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );

    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.25), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 1.25, end: 1.0), weight: 65),
    ]).animate(_controller);

    _controller.forward().then((_) {
      if (mounted) {
        widget.onArrived();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _curve.value;
        final start = widget.data.startOffset;
        final end = widget.data.endOffset;

        final linearDx = lerpDouble(start.dx, end.dx, t)!;
        final linearDy = lerpDouble(start.dy, end.dy, t)!;

        // Graceful parabolic arc bowing slightly outward
        final arcOffset =
            math.sin(t * math.pi) * (start.dx > end.dx ? 22.0 : -22.0);
        final currentX = linearDx + arcOffset;
        final currentY = linearDy;

        final width =
            lerpDouble(widget.data.startWidth, widget.data.endWidth, t)!;
        final height =
            lerpDouble(widget.data.startHeight, widget.data.endHeight, t)!;

        return Positioned(
          left: currentX,
          top: currentY,
          child: IgnorePointer(
            child: Transform.scale(
              scale: _scale.value,
              child: Container(
                width: width,
                height: height,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF69F0AE),
                      Color(0xFF00E676),
                      Color(0xFF00C853),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(width * 0.26),
                  border: Border.all(
                    color: Colors.white,
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00E676).withValues(alpha: 0.85),
                      blurRadius: 18,
                      spreadRadius: 3,
                    ),
                    const BoxShadow(
                      color: Colors.black45,
                      blurRadius: 8,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    widget.data.letter,
                    style: GoogleFonts.fredoka(
                      fontSize: width * 0.50,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF052B17),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BalloonConfettiParticle {
  double x;
  double y;
  double vx;
  double vy;
  double rotation;
  double rotationSpeed;
  double size;
  Color color;
  bool isCircle;

  _BalloonConfettiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rotation,
    required this.rotationSpeed,
    required this.size,
    required this.color,
    required this.isCircle,
  });

  void update() {
    x += vx;
    y += vy;
    rotation += rotationSpeed;
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<_BalloonConfettiParticle> particles;

  _ConfettiPainter({required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final paint = Paint()
        ..color = p.color
        ..style = PaintingStyle.fill;

      final px = p.x * size.width;
      final py = p.y * size.height;

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.rotation);

      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.6,
          ),
          paint,
        );
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => true;
}
