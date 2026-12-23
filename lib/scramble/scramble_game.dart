import 'dart:async';
import 'dart:ui';
import 'dart:math' as math;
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
import 'scramble_background.dart';
import 'scramble_home.dart';
import 'scramble_level_data.dart';
import 'scramble_level_service.dart';
import 'scramble_success.dart';

class ScrambleGameScreen extends StatefulWidget {
  final int level;

  const ScrambleGameScreen({
    super.key,
    required this.level,
  });

  @override
  State<ScrambleGameScreen> createState() => _ScrambleGameScreenState();
}

class _ScrambleGameScreenState extends State<ScrambleGameScreen>
    with TickerProviderStateMixin {
  late ScrambleLevelData _levelData;

  // Active columns of tiles: index 0 is bottom tile
  List<List<ScrambleTile>> _columns = [];
  final Set<String> _solvedWords = {};
  final List<ScrambleTile> _selectedTiles = [];
  String _currentFormedWord = '';
  Offset? _dragDirection;

  // GlobalKeys for flying animation
  final GlobalKey _gridAreaKey = GlobalKey();
  final Map<String, GlobalKey> _wordSlotKeys = {};

  // Flying word animation state
  bool _isWordFlying = false;
  int _pendingVisualCoins = 0;
  String _flyingWordText = '';
  Offset _flyingWordStart = Offset.zero;
  Offset _flyingWordEnd = Offset.zero;
  late AnimationController _flyingWordController;
  late Animation<double> _flyingWordAnimation;

  // Connecting laser trail live touch point
  Offset? _currentDragPoint;

  // Progressive character hint highlight state (persistent until word is solved)
  String? _currentHintWord;
  int _hintLetterCount = 0;
  final Set<String> _hintedTileIds = {};
  late AnimationController _hintPulseController;
  late Animation<double> _hintPulseAnimation;

  // Praise popup state
  String? _currentPraiseText;
  late AnimationController _praiseAnimController;
  late Animation<double> _praiseScaleAnimation;
  late Animation<double> _praiseOpacityAnimation;
  late Animation<double> _praiseFloatAnimation;

  // Solve burst particle explosion
  late AnimationController _burstAnimController;
  final List<_ScrambleBurstParticle> _burstParticles = [];

  // Reactive Kitty Mascot State
  String _kittyMood = 'idle'; // 'idle', 'happy', 'sad'
  late AnimationController _kittyAnimController;
  late Animation<double> _kittyBounceAnimation;
  late Animation<double> _kittyRotateAnimation;

  // Timer & Moves state
  Timer? _gameTimer;
  int _timeLeft = 90;
  int _remainingMoves = 15;
  int _totalMoves = 15;
  int _remainingShuffles = 2;
  bool _isShuffleAvailable = true;
  bool _isGameOver = false;
  bool _isGameOverDialogShowing = false;
  bool _isWatchingAd = false;
  bool _isProcessingSolve = false;

  // Shake animation controller for wrong word
  late AnimationController _shakeAnimController;
  late Animation<double> _shakeAnimation;

  // Shuffle rotation animation
  late AnimationController _shuffleAnimController;
  late Animation<double> _shuffleAnimation;

  @override
  void initState() {
    super.initState();
    AudioHelper().initialize();

    _shakeAnimController = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 12)
        .chain(CurveTween(curve: Curves.elasticIn))
        .animate(_shakeAnimController);

    _shuffleAnimController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _shuffleAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shuffleAnimController, curve: Curves.easeInOut),
    );

    // Continuous hint pulse animation for highlighted starting letter
    _hintPulseController = AnimationController(
      duration: const Duration(milliseconds: 650),
      vsync: this,
    );
    _hintPulseAnimation = Tween<double>(begin: 1.0, end: 1.14).animate(
      CurvedAnimation(parent: _hintPulseController, curve: Curves.easeInOut),
    );

    _flyingWordController = AnimationController(
      duration: const Duration(milliseconds: 450),
      vsync: this,
    );
    _flyingWordAnimation = CurvedAnimation(
      parent: _flyingWordController,
      curve: Curves.easeInOutCubic,
    );

    // Praise banner pop & float animation
    _praiseAnimController = AnimationController(
      duration: const Duration(milliseconds: 1100),
      vsync: this,
    );
    _praiseScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.25)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.25, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 45,
      ),
    ]).animate(_praiseAnimController);

    _praiseOpacityAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 25,
      ),
    ]).animate(_praiseAnimController);

    _praiseFloatAnimation = Tween<double>(begin: 0, end: -40)
        .chain(CurveTween(curve: Curves.easeOutCubic))
        .animate(_praiseAnimController);

    // Solve burst particles controller
    _burstAnimController = AnimationController(
      duration: const Duration(milliseconds: 850),
      vsync: this,
    );
    _burstAnimController.addListener(() {
      if (mounted) setState(() {});
    });

    // Reactive Kitty idle breathing animation
    _kittyAnimController = AnimationController(
      duration: const Duration(milliseconds: 1400),
      vsync: this,
    )..repeat(reverse: true);

    _kittyBounceAnimation = Tween<double>(begin: 0.0, end: -4.0)
        .chain(CurveTween(curve: Curves.easeInOutSine))
        .animate(_kittyAnimController);

    _kittyRotateAnimation = Tween<double>(begin: -0.04, end: 0.04)
        .chain(CurveTween(curve: Curves.easeInOutSine))
        .animate(_kittyAnimController);

    _loadLevel(widget.level);
    _startTimer();
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _hintPulseController.dispose();
    _shakeAnimController.dispose();
    _shuffleAnimController.dispose();
    _flyingWordController.dispose();
    _praiseAnimController.dispose();
    _burstAnimController.dispose();
    _kittyAnimController.dispose();
    super.dispose();
  }

  void _loadLevel(int level) {
    DailyService().updateTaskProgress(
      taskKey: 'play_scramble',
      gameName: 'scramble',
    );
    _levelData = ScrambleLevelCatalog.getLevelData(level);
    _solvedWords.clear();
    _selectedTiles.clear();
    _currentFormedWord = '';
    _dragDirection = null;
    _isGameOver = false;
    _isProcessingSolve = false;
    _isWordFlying = false;

    // Deep copy initial columns so tiles can collapse independently
    _columns = _levelData.initialColumns.map((col) {
      return col.map((t) => t.copyWith()).toList();
    }).toList();

    // Normalize tile.row and tile.col against actual maxRows so single-row boards match layout & touch
    int initMaxRows = 0;
    for (final col in _columns) {
      if (col.length > initMaxRows) initMaxRows = col.length;
    }
    for (int c = 0; c < _columns.length; c++) {
      for (int k = 0; k < _columns[c].length; k++) {
        _columns[c][k].col = c;
        _columns[c][k].row = initMaxRows - 1 - k;
      }
    }

    _wordSlotKeys.clear();
    for (final word in _levelData.targetWords) {
      _wordSlotKeys[word] = GlobalKey();
    }

    _timeLeft = math.max(75, _levelData.targetWords.length * 15 + 15);
    _totalMoves = _levelData.targetWords.length + 3;
    _remainingMoves = _totalMoves;
    _remainingShuffles = 2;
    _currentHintWord = null;
    _hintLetterCount = 0;
    _hintedTileIds.clear();
    try {
      _hintPulseController.stop();
      _hintPulseController.reset();
    } catch (_) {}
    _updateShuffleAvailability();
  }

  void _startTimer() {
    _gameTimer?.cancel();
    _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _isGameOver) {
        timer.cancel();
        return;
      }
      if (_timeLeft > 0) {
        setState(() {
          _timeLeft--;
        });
      } else {
        timer.cancel();
        _handleGameOver(reason: 'time');
      }
    });
  }

  void _handleGameOver({required String reason}) {
    if (_isGameOver) return;
    _isGameOver = true;
    _gameTimer?.cancel();
    AudioHelper().playTimeOutSound();

    _showGameOverDialog(reason: reason);
  }

  Future<void> _showGameOverDialog({required String reason}) async {
    if (_isGameOverDialogShowing) return;
    _isGameOverDialogShowing = true;

    final String reasonLabel =
        reason == 'time' ? "TIME'S UP!" : 'OUT OF MOVES!';
    final int movesUsed = math.max(0, _totalMoves - _remainingMoves);

    final bool isOnline = await hasInternetConnection();
    if (!mounted) return;
    final int loseCoins = isOnline
        ? GameRewardConfigService.instance.getLoseCoins(
            gameName: 'scramble',
            rule: GameRewardConfigService.instance.config.scramble,
          )
        : 0;

    if (isOnline) {
      if (loseCoins > 0) {
        Provider.of<CoinProvider>(context, listen: false)
            .addCoins(loseCoins, isWinner: false, instant: true);
      }
      final int loseScore = _solvedWords.length *
          GameRewardConfigService.instance.config.scramble
              .ruleValue('wordComplete', defaultValue: 10);
      LeaderboardService.instance.submitScore(
        gameKey: 'scramble',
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
                builder: (_) => ScrambleSuccessScreen(
                  level: widget.level,
                  isWin: false,
                  loseReason: reasonLabel,
                  coinsEarned: loseCoins,
                  movesUsed: movesUsed,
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
            final double artSize = isShort ? 105.0 : (isNarrow ? 125.0 : 150.0);

            final giveUpBtn = App3DButton.amber(
              text: 'GIVE UP',
              height: 46,
              fontSize: 14,
              width: double.infinity,
              onPressed: isRetrying
                  ? null
                  : () async {
                      Navigator.pop(dialogContext);
                      final movesUsed =
                          math.max(0, _totalMoves - _remainingMoves);
                      final bool isOnline = await hasInternetConnection();
                      if (!mounted) return;
                      final int loseCoins = isOnline
                          ? GameRewardConfigService.instance.getLoseCoins(
                              gameName: 'scramble',
                              rule: GameRewardConfigService
                                  .instance.config.scramble,
                            )
                          : 0;
                      if (isOnline && loseCoins > 0) {
                        Provider.of<CoinProvider>(context, listen: false)
                            .addCoins(loseCoins, isWinner: false, instant: true);
                        final int loseScore = _solvedWords.length *
                            GameRewardConfigService.instance.config.scramble
                                .ruleValue('wordComplete', defaultValue: 10);
                        LeaderboardService.instance.submitScore(
                          gameKey: 'scramble',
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
                                  builder: (_) => ScrambleSuccessScreen(
                                    level: widget.level,
                                    isWin: false,
                                    coinsEarned: loseCoins,
                                    movesUsed: movesUsed,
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
                        final int retryScore = _solvedWords.length *
                            GameRewardConfigService.instance.config.scramble
                                .ruleValue('wordComplete', defaultValue: 10);
                        LeaderboardService.instance.submitScore(
                          gameKey: 'scramble',
                          score: retryScore,
                        );

                        // Smooth spinner delay matching Crossword & Wordix so circular indicator is visible
                        await Future.delayed(const Duration(milliseconds: 350));
                        await coinProvider.undoCoins(4);
                        AudioHelper().playMoneySound();
                        Fluttertoast.showToast(
                          msg: "4 coins deducted to retry",
                        );

                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        _restartLevel();
                      } catch (e) {
                        debugPrint("Retry error: $e");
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
                        color: const Color(0xFF1B0733).withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 18,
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
                                reason == 'time'
                                    ? "TIME'S UP!"
                                    : "OUT OF MOVES!",
                                maxLines: 1,
                                style: GoogleFonts.fredoka(
                                  fontSize: isNarrow ? 22 : 26,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            SizedBox(height: isShort ? 10 : 16),
                            Image.asset(
                              reason == 'time'
                                  ? 'assets/time_out.png'
                                  : 'assets/out_of_moves.png',
                              width: artSize,
                              height: artSize,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Icon(
                                reason == 'time'
                                    ? Icons.timer_off_rounded
                                    : Icons.touch_app_rounded,
                                size: artSize * 0.6,
                                color: const Color(0xFFFF5252),
                              ),
                            ),
                            SizedBox(height: isShort ? 8 : 14),
                            Text(
                              "Would you like to try again?",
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
    ).then((_) {
      _isGameOverDialogShowing = false;
    });
  }

  void _spawnSolveParticles(Offset center) {
    final rand = math.Random();
    _burstParticles.clear();
    final colors = [
      const Color(0xFFFFD54F),
      const Color(0xFF00E5FF),
      const Color(0xFFFF4081),
      const Color(0xFFB388FF),
      const Color(0xFF69F0AE),
      const Color(0xFFFF9100),
      Colors.white,
    ];

    for (int i = 0; i < 24; i++) {
      final angle = (i / 24) * 2 * math.pi + (rand.nextDouble() - 0.5) * 0.4;
      final speed = 120.0 + rand.nextDouble() * 220.0;
      _burstParticles.add(
        _ScrambleBurstParticle(
          x: center.dx,
          y: center.dy,
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed - 60.0,
          size: 6.0 + rand.nextDouble() * 8.0,
          color: colors[i % colors.length],
          isStar: i.isEven,
          rotationSpeed: (rand.nextDouble() - 0.5) * 8.0,
        ),
      );
    }
    _burstAnimController.forward(from: 0.0);
  }

  void _restartLevel() {
    _gameTimer?.cancel();
    setState(() {
      _loadLevel(widget.level);
    });
    _startTimer();
  }

  /// Touch & Drag detection across the tile grid
  void _handleTouch(Offset localPos, double tileSize, double spacing) {
    if (_isProcessingSolve || _isGameOver) return;
    _currentDragPoint = localPos;

    final numCols = _columns.length;
    int maxRows = 0;
    for (final col in _columns) {
      if (col.length > maxRows) maxRows = col.length;
    }
    if (maxRows == 0) return;

    final step = tileSize + spacing;
    final int colIdx = (localPos.dx ~/ step).clamp(0, numCols - 1);
    final int rowIdx = (localPos.dy ~/ step).clamp(0, maxRows - 1);

    final colTiles = _columns[colIdx];
    final int k = maxRows - 1 - rowIdx;

    if (k < 0 || k >= colTiles.length) return;
    final ScrambleTile touchedTile = colTiles[k];

    if (touchedTile.isSolved) return;

    // 1. Initial touch on first tile
    if (_selectedTiles.isEmpty) {
      setState(() {
        touchedTile.isSelected = true;
        _selectedTiles.add(touchedTile);
        _currentFormedWord = touchedTile.letter;
        _dragDirection = null;
      });
      AudioHelper().playScramblePop(0);
      HapticFeedback.selectionClick();
      return;
    }

    // 2. Same tile: ignore
    if (touchedTile.id == _selectedTiles.last.id) return;

    // 3. Backtracking: user dragged back to previous tile
    if (_selectedTiles.length >= 2 &&
        touchedTile.id == _selectedTiles[_selectedTiles.length - 2].id) {
      setState(() {
        final last = _selectedTiles.removeLast();
        last.isSelected = false;
        if (_selectedTiles.length == 1) {
          _dragDirection = null;
        }
        _currentFormedWord = _selectedTiles.map((t) => t.letter).join('');
      });
      AudioHelper().playScramblePop(_selectedTiles.length - 1);
      HapticFeedback.selectionClick();
      return;
    }

    // 4. Moving to new tile: must be adjacent (or straight-line fast swipe)
    if (!_selectedTiles.any((t) => t.id == touchedTile.id)) {
      final lastTile = _selectedTiles.last;
      final dRow = rowIdx - lastTile.row;
      final dCol = colIdx - lastTile.col;

      final isAdjacent = (dRow.abs() + dCol.abs() == 1);
      final isStraightJump =
          (dRow == 0 && dCol.abs() > 1) || (dCol == 0 && dRow.abs() > 1);
      if (!isAdjacent && !isStraightJump) return;

      final int stepCol = dCol == 0 ? 0 : (dCol > 0 ? 1 : -1);
      final int stepRow = dRow == 0 ? 0 : (dRow > 0 ? 1 : -1);
      final int steps = math.max(dRow.abs(), dCol.abs());

      for (int s = 1; s <= steps; s++) {
        final int nextCol = lastTile.col + stepCol * s;
        final int nextRow = lastTile.row + stepRow * s;
        if (nextCol < 0 || nextCol >= numCols) break;
        final nextColTiles = _columns[nextCol];
        final int nextK = maxRows - 1 - nextRow;
        if (nextK < 0 || nextK >= nextColTiles.length) break;
        final nextTile = nextColTiles[nextK];
        if (nextTile.isSolved ||
            _selectedTiles.any((t) => t.id == nextTile.id)) {
          break;
        }

        if (_selectedTiles.length == 1) {
          setState(() {
            _dragDirection = Offset(stepCol.toDouble(), stepRow.toDouble());
            nextTile.isSelected = true;
            _selectedTiles.add(nextTile);
            _currentFormedWord = _selectedTiles.map((t) => t.letter).join('');
          });
          AudioHelper().playScramblePop(_selectedTiles.length - 1);
          HapticFeedback.selectionClick();
        } else if (_dragDirection != null &&
            stepCol.toDouble() == _dragDirection!.dx &&
            stepRow.toDouble() == _dragDirection!.dy) {
          setState(() {
            nextTile.isSelected = true;
            _selectedTiles.add(nextTile);
            _currentFormedWord = _selectedTiles.map((t) => t.letter).join('');
          });
          AudioHelper().playScramblePop(_selectedTiles.length - 1);
          HapticFeedback.selectionClick();
        } else {
          break;
        }
      }
    }
  }

  /// Finger lifted: check if formed word is a target word
  void _handleTouchEnd() {
    setState(() {
      _currentDragPoint = null;
    });
    if (_selectedTiles.isEmpty || _isProcessingSolve || _isGameOver) return;

    final formed = _currentFormedWord.toUpperCase();

    String? matchedWord;
    for (final word in _levelData.targetWords) {
      if (!_solvedWords.contains(word)) {
        // Only accept the word in the exact forward spelling order swiped by the player!
        if (word == formed) {
          matchedWord = word;
          break;
        }
      }
    }

    if (matchedWord != null) {
      _onWordSolved(matchedWord, List.from(_selectedTiles));
    } else {
      _onWordWrong();
    }
  }

  /// Handles correct word submission with flying animation and gravity collapse!
  void _onWordSolved(String word, List<ScrambleTile> solvedTiles) async {
    _isProcessingSolve = true;
    HapticFeedback.heavyImpact();
    AudioHelper().playScrambleSolve();

    // Kitty joy reaction!
    setState(() {
      if (_remainingMoves > 0) _remainingMoves--;
      _kittyMood = 'happy';
    });
    AudioHelper().playScrambleKitty();
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted && _kittyMood == 'happy') {
        setState(() => _kittyMood = 'idle');
      }
    });

    // Combo praise popup
    final praises = [
      'PURR-FECT! 🐾',
      'SWEET! 🍬',
      'AWESOME! ✨',
      'FANTASTIC! 🌟',
      'GENIUS! 🧠',
      'SUPERB! 🎯',
      'BRILLIANT! 💎',
    ];
    setState(() {
      _currentPraiseText = praises[math.Random().nextInt(praises.length)];
    });
    AudioHelper().playScramblePraise();
    _praiseAnimController.forward(from: 0.0);

    // Solve sparkles & star burst particles
    final RenderBox? gBox =
        _gridAreaKey.currentContext?.findRenderObject() as RenderBox?;
    if (gBox != null) {
      final center = Offset(gBox.size.width / 2, gBox.size.height / 2);
      _spawnSolveParticles(center);
    }

    // Calculate start offset for flying word animation from center of selected tiles
    final RenderBox? gridBox =
        _gridAreaKey.currentContext?.findRenderObject() as RenderBox?;
    final RenderBox? slotBox =
        _wordSlotKeys[word]?.currentContext?.findRenderObject() as RenderBox?;

    if (gridBox != null && slotBox != null) {
      final gridOrigin = gridBox.localToGlobal(Offset.zero);
      final slotOrigin = slotBox.localToGlobal(Offset.zero);

      _flyingWordStart = Offset(
        gridOrigin.dx + (gridBox.size.width / 2),
        gridOrigin.dy + 20,
      );
      _flyingWordEnd = Offset(
        slotOrigin.dx + (slotBox.size.width / 2),
        slotOrigin.dy + (slotBox.size.height / 2),
      );
      _flyingWordText = word;

      setState(() {
        _isWordFlying = true;
      });

      _flyingWordController.forward(from: 0.0);
    }

    await Future.delayed(const Duration(milliseconds: 380));

    // Remove solved tiles from their columns (GRAVITY COLLAPSE!)
    setState(() {
      _solvedWords.add(word);
      _isWordFlying = false;

      final solvedIds = solvedTiles.map((t) => t.id).toSet();
      for (final col in _columns) {
        col.removeWhere((t) => solvedIds.contains(t.id));
      }

      // Slide columns together horizontally when a column becomes completely empty
      _columns.removeWhere((col) => col.isEmpty);

      // Update remaining tiles rows and columns based on new column heights & compaction
      int newMaxRows = 0;
      for (final col in _columns) {
        if (col.length > newMaxRows) newMaxRows = col.length;
      }
      for (int c = 0; c < _columns.length; c++) {
        final col = _columns[c];
        for (int k = 0; k < col.length; k++) {
          col[k].col = c;
          col[k].row = newMaxRows - 1 - k;
          col[k].isSelected = false;
        }
      }

      _selectedTiles.clear();
      _currentFormedWord = '';
      _dragDirection = null;

      // Clear persistent hint if the hinted word or its tiles were solved
      if (_currentHintWord == word ||
          _hintedTileIds.any((id) => solvedIds.contains(id))) {
        _currentHintWord = null;
        _hintLetterCount = 0;
        _hintedTileIds.clear();
        _hintPulseController.stop();
        _hintPulseController.reset();
      }
    });

    AudioHelper().playScrambleCollapse();

    await Future.delayed(const Duration(milliseconds: 200));
    _isProcessingSolve = false;

    if (mounted) {
      setState(() {
        _updateShuffleAvailability();
      });
    }

    // Check if entire level is cleared
    if (_solvedWords.length == _levelData.targetWords.length) {
      _gameTimer?.cancel();
      final movesUsed = math.max(0, _totalMoves - _remainingMoves);

      final bool isOnline = await hasInternetConnection();
      final int rewardCoins = isOnline
          ? GameRewardConfigService.instance.calculateWordWinCoins(
              gameName: 'scramble',
              rule: GameRewardConfigService.instance.config.scramble,
              wordsCount: _solvedWords.length,
            )
          : 0;

      // Credit coins and save level immediately before delay/Ad so early exit never loses progress
      if (mounted) {
        setState(() => _pendingVisualCoins = rewardCoins);
      }
      if (isOnline) {
        Provider.of<CoinProvider>(context, listen: false)
            .addCoins(rewardCoins, isWinner: false, instant: true);
        final int winScore = _solvedWords.length *
            GameRewardConfigService.instance.config.scramble
                .ruleValue('wordComplete', defaultValue: 10);
        LeaderboardService.instance.submitScore(
          gameKey: 'scramble',
          score: winScore,
        );
        DailyService().updateTaskProgress(
          taskKey: 'win_scramble',
          gameName: 'scramble',
          showSnackbar: false,
        );
      } else {
        Fluttertoast.showToast(
          msg: "Offline mode: No coins or daily progress earned.",
        );
      }
      ScrambleLevelService.completeLevel(widget.level, stars: 3);

      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AdPlaybackPage(
            isRewardAd: false,
            onAdComplete: () {
              if (!mounted) return;
              if (isOnline) {
                DailyService().notifyIfCompleted('win_scramble');
              }
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => ScrambleSuccessScreen(
                    level: widget.level,
                    coinsEarned: rewardCoins,
                    isWin: true,
                    movesUsed: movesUsed,
                    alreadyCredited: true,
                  ),
                ),
              );
            },
          ),
        ),
      );
    } else if (_remainingMoves <= 0) {
      _handleGameOver(reason: 'moves');
    }
  }

  /// Triggers invalid word shake and sound
  void _onWordWrong() async {
    if (_selectedTiles.length >= 2) {
      setState(() {
        if (_remainingMoves > 0) _remainingMoves--;
        _kittyMood = 'sad';
      });
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted && _kittyMood == 'sad') {
          setState(() => _kittyMood = 'idle');
        }
      });
      AudioHelper().playNotFoundSound();
      HapticFeedback.vibrate();

      try {
        await _shakeAnimController.forward(from: 0);
      } catch (_) {}

      if (_remainingMoves <= 0 && !_isGameOver) {
        _handleGameOver(reason: 'moves');
      }
    }

    if (mounted) {
      setState(() {
        for (final t in _selectedTiles) {
          t.isSelected = false;
        }
        _selectedTiles.clear();
        _currentFormedWord = '';
        _dragDirection = null;
      });
    }
  }

  void _showConfirmationDialog(String actionType, VoidCallback onConfirm) {
    _gameTimer?.cancel();
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        final double screenWidth = MediaQuery.sizeOf(dialogContext).width;
        final bool isNarrow = screenWidth < 360;
        final bool stackButtons = screenWidth < 340;

        final coinsBtn = App3DButton.amber(
          text: actionType == 'shuffle' ? '5 COINS' : '10 COINS',
          height: 46,
          fontSize: 13,
          width: double.infinity,
          onPressed: () {
            Navigator.pop(dialogContext);
            onConfirm();
          },
        );

        final watchAdBtn = App3DButton.cyan(
          text: 'WATCH AD',
          height: 46,
          fontSize: 13,
          width: double.infinity,
          onPressed: () {
            _isWatchingAd = true;
            Navigator.pop(dialogContext);
            _gameTimer?.cancel();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AdPlaybackPage(
                  isRewardAd: true,
                  onAdComplete: () {
                    if (actionType == 'extra_move') {
                      _addExtraMove(useCoins: false);
                    } else if (actionType == 'shuffle') {
                      _performShuffle(useCoins: false);
                    } else {
                      _useHint(useCoins: false);
                    }
                  },
                ),
              ),
            ).then((_) {
              _isWatchingAd = false;
              if (mounted && !_isGameOver) {
                _startTimer();
              }
            });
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
                  padding: EdgeInsets.all(isNarrow ? 20 : 28),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B0733).withValues(alpha: 0.90),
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
                            actionType == 'extra_move'
                                ? 'EXTRA MOVE'
                                : actionType == 'shuffle'
                                    ? 'SHUFFLE LETTERS'
                                    : 'GET HINT',
                            maxLines: 1,
                            style: GoogleFonts.fredoka(
                              fontSize: isNarrow ? 21 : 24,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        SizedBox(height: isNarrow ? 12 : 15),
                        Text(
                          actionType == 'extra_move'
                              ? 'Use 10 coins or watch an ad to get 2 extra moves.'
                              : actionType == 'shuffle'
                                  ? 'Use 5 coins or watch an ad to shuffle letter tiles.'
                                  : 'Use 10 coins or watch an ad to solve an unsolved word.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isNarrow ? 14 : 15,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                        SizedBox(height: isNarrow ? 20 : 28),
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
    ).then((_) {
      if (mounted && !_isGameOver && !_isWatchingAd) {
        _startTimer();
      }
    });
  }

  void _showInsufficientCoinsDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        final double screenWidth = MediaQuery.sizeOf(dialogCtx).width;
        final bool isNarrow = screenWidth < 360;
        final bool stackButtons = screenWidth < 340;

        final returnBtn = App3DButton(
          height: 48,
          width: double.infinity,
          color: const Color(0xFF4A148C),
          topHighlightColor: const Color(0xFF7B1FA2),
          shadowColor: const Color(0xFF1E0338),
          onPressed: () => Navigator.pop(dialogCtx),
          child: Text(
            'RETURN',
            style: GoogleFonts.fredoka(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.white70,
            ),
          ),
        );

        final watchAdBtn = App3DButton(
          height: 48,
          width: double.infinity,
          color: const Color(0xFFAB47BC),
          topHighlightColor: const Color(0xFFCE93D8),
          shadowColor: const Color(0xFF4A148C),
          onPressed: () {
            Navigator.pop(dialogCtx);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AdPlaybackPage(
                  isRewardAd: true,
                  onAdComplete: () {
                    Provider.of<CoinProvider>(context, listen: false)
                        .addCoins(5);
                  },
                ),
              ),
            );
          },
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.ondemand_video_rounded,
                    color: Colors.white, size: 16),
                const SizedBox(width: 6),
                Text(
                  '+5 COINS',
                  style: GoogleFonts.fredoka(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        );

        return AlertDialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: EdgeInsets.symmetric(
            horizontal: isNarrow ? 16 : 24,
            vertical: 24,
          ),
          contentPadding: EdgeInsets.zero,
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  padding: EdgeInsets.all(isNarrow ? 20 : 26),
                  decoration: BoxDecoration(
                    color: const Color(0xFF230D42).withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: const Color(0xFFD500F9).withValues(alpha: 0.4),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFD500F9).withValues(alpha: 0.2),
                        blurRadius: 30,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: isNarrow ? 54 : 64,
                          height: isNarrow ? 54 : 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFFD700), Color(0xFFFF9100)],
                            ),
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFD500F9)
                                    .withValues(alpha: 0.5),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.monetization_on_rounded,
                            color: Colors.white,
                            size: isNarrow ? 30 : 36,
                          ),
                        ),
                        SizedBox(height: isNarrow ? 14 : 18),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'NOT ENOUGH COINS!',
                            maxLines: 1,
                            style: GoogleFonts.fredoka(
                              fontSize: isNarrow ? 19 : 22,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'You need 4 coins to continue or retry.\nWatch a quick ad to claim free bonus coins!',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.nunito(
                            fontSize: isNarrow ? 13 : 14,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: isNarrow ? 18 : 24),
                        if (stackButtons) ...[
                          watchAdBtn,
                          const SizedBox(height: 10),
                          returnBtn,
                        ] else
                          Row(
                            children: [
                              Expanded(child: returnBtn),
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

  void _addExtraMove({bool useCoins = true}) async {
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
    setState(() {
      _remainingMoves += 2;
      _totalMoves += 2;
    });
    Fluttertoast.showToast(msg: "+2 Extra Moves added!");
  }

  /// Scans the active board to locate an unbroken, contiguous line of tiles matching [word]
  /// that can currently be swiped by the player (vertical top-to-bottom/bottom-to-top or horizontal left-to-right/right-to-left).
  List<ScrambleTile>? _findPlayableWordTiles(String word) {
    final int len = word.length;

    // 1. Check all columns for contiguous vertical placement
    for (int c = 0; c < _columns.length; c++) {
      final col = _columns[c];
      if (col.length < len) continue;

      // Top to bottom reading (most common in scramble):
      for (int k = col.length - 1; k >= len - 1; k--) {
        bool match = true;
        final List<ScrambleTile> candidate = [];
        for (int i = 0; i < len; i++) {
          final tile = col[k - i];
          if (tile.isSolved || tile.letter.toUpperCase() != word[i].toUpperCase()) {
            match = false;
            break;
          }
          candidate.add(tile);
        }
        if (match) return candidate;
      }

      // Bottom to top reading:
      for (int k = 0; k <= col.length - len; k++) {
        bool match = true;
        final List<ScrambleTile> candidate = [];
        for (int i = 0; i < len; i++) {
          final tile = col[k + i];
          if (tile.isSolved || tile.letter.toUpperCase() != word[i].toUpperCase()) {
            match = false;
            break;
          }
          candidate.add(tile);
        }
        if (match) return candidate;
      }
    }

    // 2. Check all horizontal rows across adjacent columns
    int maxRows = 0;
    for (final col in _columns) {
      if (col.length > maxRows) maxRows = col.length;
    }

    final Map<String, ScrambleTile> gridMap = {};
    for (int c = 0; c < _columns.length; c++) {
      final col = _columns[c];
      for (int k = 0; k < col.length; k++) {
        final tile = col[k];
        if (!tile.isSolved) {
          final row = maxRows - 1 - k;
          gridMap['${row}_$c'] = tile;
        }
      }
    }

    for (int r = 0; r < maxRows; r++) {
      // Horizontal: Left to right
      for (int startCol = 0; startCol <= _columns.length - len; startCol++) {
        bool match = true;
        final List<ScrambleTile> candidate = [];
        for (int i = 0; i < len; i++) {
          final tile = gridMap['${r}_${startCol + i}'];
          if (tile == null || tile.letter.toUpperCase() != word[i].toUpperCase()) {
            match = false;
            break;
          }
          candidate.add(tile);
        }
        if (match) return candidate;
      }

      // Horizontal: Right to left (e.g. board has "N I A P", swiping right to left forms "P A I N")
      for (int startCol = _columns.length - 1; startCol >= len - 1; startCol--) {
        bool match = true;
        final List<ScrambleTile> candidate = [];
        for (int i = 0; i < len; i++) {
          final tile = gridMap['${r}_${startCol - i}'];
          if (tile == null || tile.letter.toUpperCase() != word[i].toUpperCase()) {
            match = false;
            break;
          }
          candidate.add(tile);
        }
        if (match) return candidate;
      }
    }

    return null;
  }

  /// Progressive Hint:
  /// - ONLY hints words that are CURRENTLY PLAYABLE on the board (no blocked/buried words).
  /// - 1st Hint: Highlights 1st letter of the playable word (stays permanently on).
  /// - 2nd Hint: Highlights 2nd letter of that same word (1st & 2nd both stay on).
  /// - 3rd / 4th Hint: Progressively reveals subsequent letters until entire word is illuminated!
  /// - Highlight never turns off automatically; it remains until the word is solved.
  void _useHint({bool useCoins = true}) async {
    final coinProvider = Provider.of<CoinProvider>(context, listen: false);
    if (useCoins && coinProvider.coins < 10) {
      _showInsufficientCoinsDialog();
      return;
    }

    final remainingWords =
        _levelData.targetWords.where((w) => !_solvedWords.contains(w)).toList();
    if (remainingWords.isEmpty) {
      Fluttertoast.showToast(msg: "All words already solved!");
      return;
    }

    // Check if the currently hinted word is still valid and playable on the active board
    List<ScrambleTile>? playableTiles;
    if (_currentHintWord != null && !_solvedWords.contains(_currentHintWord)) {
      playableTiles = _findPlayableWordTiles(_currentHintWord!);
    }

    // If no active hint word or current one is no longer directly playable, pick the first playable word
    if (playableTiles == null || _currentHintWord == null) {
      for (final w in remainingWords) {
        final tiles = _findPlayableWordTiles(w);
        if (tiles != null) {
          _currentHintWord = w;
          playableTiles = tiles;
          _hintLetterCount = 0;
          _hintedTileIds.clear();
          break;
        }
      }
    }

    // Edge case fallback: if no strictly contiguous straight line found,
    // collect tiles matching the letters of the word so progressive hint reveals each letter in order
    if (playableTiles == null) {
      String? fallbackWord;
      List<ScrambleTile>? fallbackTiles;

      final wordsToTry = (_currentHintWord != null && remainingWords.contains(_currentHintWord))
          ? [_currentHintWord!, ...remainingWords.where((w) => w != _currentHintWord)]
          : remainingWords;

      for (final w in wordsToTry) {
        final List<ScrambleTile> matched = [];
        final Set<String> usedTileIds = {};

        for (int i = 0; i < w.length; i++) {
          final ch = w[i].toUpperCase();
          ScrambleTile? foundTile;
          for (final col in _columns) {
            for (final t in col) {
              if (!t.isSolved &&
                  !usedTileIds.contains(t.id) &&
                  t.letter.toUpperCase() == ch) {
                foundTile = t;
                break;
              }
            }
            if (foundTile != null) break;
          }
          if (foundTile != null) {
            matched.add(foundTile);
            usedTileIds.add(foundTile.id);
          } else {
            break;
          }
        }

        if (matched.length == w.length) {
          fallbackWord = w;
          fallbackTiles = matched;
          break;
        }
      }

      if (fallbackWord != null && fallbackTiles != null) {
        if (_currentHintWord != fallbackWord) {
          _currentHintWord = fallbackWord;
          _hintLetterCount = 0;
          _hintedTileIds.clear();
        }
        playableTiles = fallbackTiles;
      }
    }

    if (playableTiles == null || playableTiles.isEmpty) {
      Fluttertoast.showToast(msg: "No hints currently available!");
      return;
    }

    // If all letters of current word are ALREADY highlighted:
    if (_hintLetterCount >= playableTiles.length) {
      // Find the next playable unsolved word
      String? nextWord;
      List<ScrambleTile>? nextTiles;
      for (final w in remainingWords) {
        if (w != _currentHintWord) {
          final t = _findPlayableWordTiles(w);
          if (t != null) {
            nextWord = w;
            nextTiles = t;
            break;
          }
        }
      }

      if (nextWord != null && nextTiles != null) {
        _currentHintWord = nextWord;
        playableTiles = nextTiles;
        _hintLetterCount = 0;
        _hintedTileIds.clear();
      } else {
        Fluttertoast.showToast(
          msg: "Word '$_currentHintWord' is fully highlighted! Swipe to solve!",
          gravity: ToastGravity.CENTER,
        );
        return;
      }
    }

    // Deduct coins only when hint actually reveals a new letter
    if (useCoins) {
      await coinProvider.undoCoins(10);
      AudioHelper().playMoneySound();
    }

    DailyService().updateTaskProgress(
      taskKey: 'use_hint',
      increment: 1,
      gameName: 'Scramble',
    );
    AudioHelper().playHintSound();
    HapticFeedback.mediumImpact();

    // Increment hint letter count and persist tile IDs in _hintedTileIds
    _hintLetterCount++;
    setState(() {
      for (int i = 0; i < _hintLetterCount && i < playableTiles!.length; i++) {
        _hintedTileIds.add(playableTiles[i].id);
      }
    });

    _hintPulseController.repeat(reverse: true);

    final charRevealed = playableTiles[_hintLetterCount - 1].letter;
    Fluttertoast.showToast(
      msg: "Hint ($_hintLetterCount/${playableTiles.length}): '$charRevealed'",
      gravity: ToastGravity.BOTTOM,
    );
  }

  String _getBoardSignature(List<List<ScrambleTile>> cols) {
    return cols
        .where((c) => c.isNotEmpty)
        .map((col) => col.map((t) => t.letter).join(''))
        .join('|');
  }

  void _updateShuffleAvailability() {
    final remainingWords =
        _levelData.targetWords.where((w) => !_solvedWords.contains(w)).toList();
    // Shuffle is possible whenever there are 2 or more words remaining to rearrange!
    _isShuffleAvailable = remainingWords.length > 1;
  }

  void _onShuffleTapped() {
    if (!_isShuffleAvailable) {
      HapticFeedback.lightImpact();
      Fluttertoast.showToast(
        msg: "Shuffle not possible!",
        gravity: ToastGravity.BOTTOM,
      );
      return;
    }

    if (_remainingShuffles > 0) {
      _performShuffle(useCoins: false);
    } else {
      _showConfirmationDialog('shuffle', () => _performShuffle(useCoins: true));
    }
  }

  void _performShuffle({bool useCoins = true}) async {
    final remainingWords =
        _levelData.targetWords.where((w) => !_solvedWords.contains(w)).toList();

    if (remainingWords.length <= 1) {
      setState(() => _isShuffleAvailable = false);
      Fluttertoast.showToast(msg: "Shuffle not possible!");
      return;
    }

    final currentSig = _getBoardSignature(_columns);
    List<List<ScrambleTile>>? newCols;
    for (int i = 0; i < 50; i++) {
      final candidate = ScramblePuzzleEngine.repackRemainingWords(
        remainingWords: remainingWords,
        cols: _levelData.cols,
        seed: _levelData.level * 1000 +
            _remainingShuffles * 47 +
            DateTime.now().microsecondsSinceEpoch +
            i * 41,
      );
      if (candidate.any((c) => c.isNotEmpty) &&
          _getBoardSignature(candidate) != currentSig) {
        newCols = candidate;
        break;
      }
    }

    if (newCols == null || !newCols.any((c) => c.isNotEmpty) || _getBoardSignature(newCols) == currentSig) {
      // Fallback: shift non-empty columns to guarantee changed layout
      if (newCols != null && newCols.any((c) => c.isNotEmpty)) {
        final nonEmpty = newCols.where((c) => c.isNotEmpty).toList();
        if (nonEmpty.length > 1) {
          final shifted = [nonEmpty.last, ...nonEmpty.sublist(0, nonEmpty.length - 1)];
          newCols = shifted;
        }
      }
    }

    if (newCols == null || !newCols.any((c) => c.isNotEmpty) || _getBoardSignature(newCols) == currentSig) {
      setState(() => _isShuffleAvailable = false);
      Fluttertoast.showToast(msg: "Shuffle not possible!");
      return;
    }

    if (useCoins) {
      final coinProvider = Provider.of<CoinProvider>(context, listen: false);
      if (coinProvider.coins < 5) {
        _showInsufficientCoinsDialog();
        return;
      }
      coinProvider.undoCoins(5);
      AudioHelper().playMoneySound();
    }

    DailyService().updateTaskProgress(
      taskKey: 'use_hint',
      increment: 1,
      gameName: 'Scramble',
    );
    AudioHelper().playScrambleShuffle();
    _shuffleAnimController.forward(from: 0.0);
    HapticFeedback.lightImpact();
    AudioHelper().playButtonSound();

    setState(() {
      if (_remainingShuffles > 0 && !useCoins) {
        _remainingShuffles--;
      }

      newCols!.removeWhere((col) => col.isEmpty);
      _columns = newCols;

      // Update remaining tiles rows and columns based on new column heights & compaction
      int newMaxRows = 0;
      for (final col in _columns) {
        if (col.length > newMaxRows) newMaxRows = col.length;
      }
      for (int c = 0; c < _columns.length; c++) {
        final col = _columns[c];
        for (int k = 0; k < col.length; k++) {
          col[k].col = c;
          col[k].row = newMaxRows - 1 - k;
          col[k].isSelected = false;
        }
      }

      _selectedTiles.clear();
      _currentFormedWord = '';
      _dragDirection = null;

      _currentHintWord = null;
      _hintLetterCount = 0;
      _hintedTileIds.clear();
      _hintPulseController.stop();
      _hintPulseController.reset();

      _updateShuffleAvailability();
    });

    Fluttertoast.showToast(
      msg: useCoins
          ? "Board shuffled! -5 coins"
          : (_remainingShuffles > 0
              ? "Free Shuffle used! ($_remainingShuffles left)"
              : "Free shuffles used! Next shuffles cost 5 coins."),
    );
  }

  void _showExitConfirmationDialog() {
    _gameTimer?.cancel();

    showDialog(
      context: context,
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
            _gameTimer?.cancel();
            Navigator.pop(ctx);
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (context) => const ScrambleHomeScreen(),
              ),
              (route) => route.isFirst,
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
                    color: const Color(0xFF230D42).withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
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
                            'PAUSE GAME?',
                            maxLines: 1,
                            style: GoogleFonts.fredoka(
                              fontSize: isNarrow ? 20 : 22,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Do you want to return to the Word Scramble menu?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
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
    ).then((_) {
      if (mounted && !_isGameOver) {
        _startTimer();
      }
    });
  }

  Widget _buildTimerBadge({bool isCompact = false}) {
    final isLowTime = _timeLeft <= 15;
    final ringColor =
        isLowTime ? const Color(0xFFFF5252) : const Color(0xFF00E5FF);
    final minutes = (_timeLeft ~/ 60).toString().padLeft(2, '0');
    final seconds = (_timeLeft % 60).toString().padLeft(2, '0');

    return Container(
      height: isCompact ? 34 : 38,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 14,
        vertical: isCompact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0F3057).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: ringColor.withValues(alpha: isLowTime ? 0.9 : 0.45),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: ringColor.withValues(alpha: isLowTime ? 0.45 : 0.2),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timer_outlined,
            color: ringColor,
            size: isCompact ? 16 : 18,
          ),
          SizedBox(width: isCompact ? 4 : 6),
          Text(
            "$minutes:$seconds",
            style: TextStyle(
              color: isLowTime ? const Color(0xFFFF5252) : Colors.white,
              fontSize: isCompact ? 12.5 : 14.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMovesBadge({bool isCompact = false}) {
    final isLowMoves = _remainingMoves <= 3;
    final ringColor =
        isLowMoves ? const Color(0xFFFF5252) : const Color(0xFFFFD700);

    return Container(
      height: isCompact ? 34 : 38,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 14,
        vertical: isCompact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0F3057).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: ringColor.withValues(alpha: isLowMoves ? 0.9 : 0.45),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: ringColor.withValues(alpha: isLowMoves ? 0.45 : 0.2),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.touch_app_rounded,
            color: ringColor,
            size: isCompact ? 16 : 18,
          ),
          SizedBox(width: isCompact ? 4 : 6),
          Text(
            "Moves: $_remainingMoves",
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToFirstAscent: false,
              applyHeightToLastDescent: false,
            ),
            style: TextStyle(
              color: isLowMoves ? const Color(0xFFFF5252) : Colors.white,
              fontSize: isCompact ? 12.5 : 14.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShuffleButton() {
    final isAvailable = _isShuffleAvailable;

    return GestureDetector(
      onTap: _onShuffleTapped,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isAvailable
                ? const [Color(0xFFAB47BC), Color(0xFF7B1FA2)]
                : const [Color(0xFF616161), Color(0xFF424242)],
          ),
          borderRadius: BorderRadius.circular(21),
          border: Border.all(
            color: isAvailable ? const Color(0xFFCE93D8) : const Color(0xFF757575),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: isAvailable
                  ? const Color(0xFF7B1FA2).withValues(alpha: 0.4)
                  : Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            RotationTransition(
              turns: _shuffleAnimation,
              child: Icon(
                Icons.shuffle_rounded,
                color: isAvailable ? Colors.white : Colors.white38,
                size: 18,
              ),
            ),
            const SizedBox(width: 6),
            if (_remainingShuffles > 0)
              Text(
                '$_remainingShuffles',
                style: GoogleFonts.fredoka(
                  color: isAvailable ? Colors.white : Colors.white38,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              )
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: isAvailable ? 1.0 : 0.35,
                    child: Image.asset('assets/coin.png', width: 14, height: 14),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '5',
                    style: GoogleFonts.fredoka(
                      color: isAvailable ? Colors.white : Colors.white38,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final bool isUltraNarrow = screenWidth < 310;
    final bool isNarrow = screenWidth < 360;
    final bool isNarrowTop = screenWidth < 380;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _showExitConfirmationDialog();
        }
      },
      child: Scaffold(
        body: ScrambleCosmicBackground(
          child: Stack(
            children: [
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 550),
                    child: Column(
                      children: [
                        // 1. Top HUD Bar (< Level X, Coins, Hint & Extra Moves)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isUltraNarrow
                                ? 8.0
                                : (isNarrowTop ? 10.0 : 16.0),
                            vertical: 6.0,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Left: 3D Back (+ Level on wider screens)
                              App3DButton(
                                height: isUltraNarrow
                                    ? 34
                                    : (isNarrowTop ? 38 : 44),
                                borderRadius: 22.0,
                                depth: 3.5,
                                gradientColors: const [
                                  Color(0xFF0F3057),
                                  Color(0xFF00587A),
                                ],
                                shadowColor: const Color(0xFF002238),
                                glowColor: const Color(0xFF00E5FF),
                                onPressed: _showExitConfirmationDialog,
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
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),

                              SizedBox(width: isUltraNarrow ? 4 : 8),

                              // Center: Coin Balance
                              Expanded(
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Transform.scale(
                                      scale: isUltraNarrow
                                          ? 0.80
                                          : (isNarrowTop ? 0.90 : 1.0),
                                      child: CoinBalanceWidget(
                                        pendingVisualCoins: _pendingVisualCoins,
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              SizedBox(width: isUltraNarrow ? 4 : 8),

                              // Right: Hint and Extra Moves Buttons
                              Align(
                                alignment: Alignment.centerRight,
                                widthFactor: isUltraNarrow
                                    ? 0.74
                                    : (isNarrowTop ? 0.86 : 1.0),
                                child: Transform.scale(
                                  scale: isUltraNarrow
                                      ? 0.74
                                      : (isNarrowTop ? 0.86 : 1.0),
                                  alignment: Alignment.centerRight,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CustomHintButton(
                                        icon: Icons.lightbulb_outline,
                                        value: 10,
                                        showCoin: true,
                                        onPressed: () =>
                                            _showConfirmationDialog(
                                          'hint',
                                          () => _useHint(),
                                        ),
                                      ),
                                      SizedBox(width: isNarrowTop ? 6.0 : 10.0),
                                      CustomHintButton(
                                        icon: Icons.auto_fix_high,
                                        value: 10,
                                        showCoin: true,
                                        onPressed: () =>
                                            _showConfirmationDialog(
                                          'extra_move',
                                          () => _addExtraMove(),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // 2. Top Clue Card with Word Slots (Dot slots turning into Blue Pills!)
                        _buildTopClueArea(
                          isNarrow: isNarrow,
                          isUltraNarrow: isUltraNarrow,
                        ),

                        // 3 & 4. Centered Playing Arena inside Expanded with LayoutBuilder & FittedBox to prevent ANY RenderFlex overflow
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final double availableHeight =
                                  constraints.maxHeight;
                              return Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.center,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _buildFloatingPreviewPill(),
                                      const SizedBox(height: 6),
                                      _buildLetterBlockStack(
                                        maxAvailableHeight: availableHeight,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                        // 5. Bottom Overlay: Timer on Left, Shuffle in Center, Moves on Right
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal:
                                isUltraNarrow ? 10 : (isNarrow ? 12 : 16),
                            vertical: isNarrow ? 8 : 10,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: _buildTimerBadge(isCompact: isNarrow),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Transform.scale(
                                scale: isUltraNarrow
                                    ? 0.80
                                    : (isNarrow ? 0.90 : 1.0),
                                child: _buildShuffleButton(),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: _buildMovesBadge(isCompact: isNarrow),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 6. Flying Word Animation Overlay (flies from grid to top card - Image 3)
              if (_isWordFlying) _buildFlyingWordOverlay(),

              // 7. Solve Burst Confetti & Sparkles Overlay
              if (_burstAnimController.isAnimating)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _ScrambleBurstPainter(
                        particles: _burstParticles,
                        progress: _burstAnimController.value,
                      ),
                    ),
                  ),
                ),

              // 8. Juicy Combo Praise Popups Overlay (PURR-FECT!, SWEET!, etc.)
              if (_currentPraiseText != null)
                Positioned(
                  top: MediaQuery.of(context).size.height * 0.31,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: _buildPraisePopup(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Top Clue & Word Slots Box (matching Image 1, 3, 4 - compact & elegant, zero squeeze)
  Widget _buildTopClueArea({
    bool isNarrow = false,
    bool isUltraNarrow = false,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isUltraNarrow ? 10 : (isNarrow ? 12 : 16),
        vertical: 2,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isNarrow ? 10 : 12,
        vertical: isNarrow ? 6 : 7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF180833).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Theme Title + Animated Kitty Mascot
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildKittyMascotWidget(),
              SizedBox(width: isNarrow ? 8 : 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _levelData.emoji,
                            style: TextStyle(fontSize: isNarrow ? 14 : 16),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _levelData.themeTitle,
                            maxLines: 1,
                            style: GoogleFonts.fredoka(
                              fontSize: isNarrow ? 14.5 : 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Find all hidden words',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: isNarrow ? 10 : 11,
                          color: const Color(0xFFCE93D8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Word slots: Dot circles for unsolved, vibrant blue pills for solved!
          Wrap(
            spacing: 8,
            runSpacing: 5,
            alignment: WrapAlignment.center,
            children: _levelData.targetWords.map((word) {
              final isSolved = _solvedWords.contains(word);
              return Container(
                key: _wordSlotKeys[word],
                child: isSolved
                    ? _buildSolvedWordPill(word)
                    : _buildUnsolvedWordDots(word),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  /// Dot slots for hidden word (Image 1 - compact dots that fit gracefully side-by-side)
  Widget _buildUnsolvedWordDots(String word) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: const Color(0xFF28104E).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(word.length, (index) {
          return Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF3F1B78),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  /// Solved vibrant Blue 3D Pill (Image 3 & 4)
  Widget _buildSolvedWordPill(String word) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF29B6F6),
            Color(0xFF0288D1),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE1F5FE),
          width: 1.2,
        ),
        boxShadow: [
          const BoxShadow(
            color: Color(0xFF01579B),
            offset: Offset(0, 2),
            blurRadius: 0,
          ),
          BoxShadow(
            color: const Color(0xFF0288D1).withValues(alpha: 0.45),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        word,
        style: GoogleFonts.fredoka(
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
          color: Colors.white,
          letterSpacing: 1.2,
          shadows: [
            Shadow(
              color: Colors.black.withValues(alpha: 0.35),
              offset: const Offset(0, 1.5),
              blurRadius: 2,
            ),
          ],
        ),
      ),
    );
  }

  /// Floating Orange Word Preview Capsule (Image 2)
  Widget _buildFloatingPreviewPill() {
    return AnimatedBuilder(
      animation: _shakeAnimation,
      builder: (_, child) => Transform.translate(
        offset: Offset(_shakeAnimation.value, 0),
        child: child,
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: _currentFormedWord.isNotEmpty ? 1.0 : 0.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFE040FB),
                Color(0xFFBA68C8),
                Color(0xFF7C4DFF),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFF3E5F5),
              width: 2,
            ),
            boxShadow: [
              const BoxShadow(
                color: Color(0xFF38006B),
                offset: Offset(0, 4),
                blurRadius: 0,
              ),
              BoxShadow(
                color: const Color(0xFFD500F9).withValues(alpha: 0.5),
                blurRadius: 14,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Text(
            _currentFormedWord,
            style: GoogleFonts.fredoka(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 2.0,
              shadows: [
                Shadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  offset: const Offset(0, 1.5),
                  blurRadius: 3,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Grounded 2.5D Letter Blocks Stack with Slide Detection (Image 1, 2, 3, 4)
  Widget _buildLetterBlockStack({double? maxAvailableHeight}) {
    final numCols = _columns.length;
    int maxRows = 0;
    for (final col in _columns) {
      if (col.length > maxRows) maxRows = col.length;
    }
    if (maxRows == 0) return const SizedBox.shrink();

    // Dynamically calculate tileSize to guarantee it fits inside available vertical & horizontal space
    final double spacing = 2.0;
    final double screenW = MediaQuery.of(context).size.width;
    final double maxGridH = (maxAvailableHeight != null && maxAvailableHeight > 100)
        ? (maxAvailableHeight - 40)
        : (MediaQuery.of(context).size.height * 0.45);
    final double maxTileFromHeight =
        (maxGridH - ((maxRows - 1) * spacing)) / maxRows;
    final double desiredWidthTile =
        ((screenW - 32) - ((numCols - 1) * spacing)) / numCols;
    final double tileSize =
        math.min(desiredWidthTile, maxTileFromHeight).clamp(38.0, 58.0);
    final step = tileSize + spacing;

    final totalWidth = numCols * step - spacing;
    final totalHeight = maxRows * step - spacing;

    // Calculate center points of currently selected tiles for glowing laser beam
    final List<Offset> selectedCenters = [];
    for (final tile in _selectedTiles) {
      final double left = tile.col * step;
      final double top = tile.row * step;
      selectedCenters.add(Offset(left + tileSize / 2, top + tileSize / 2));
    }

    return Center(
      child: GestureDetector(
        key: _gridAreaKey,
        onPanStart: (details) =>
            _handleTouch(details.localPosition, tileSize, spacing),
        onPanUpdate: (details) =>
            _handleTouch(details.localPosition, tileSize, spacing),
        onPanEnd: (_) => _handleTouchEnd(),
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: totalWidth,
          height: totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Subtle grounded shelf/shadow beneath the block structure
              Positioned(
                bottom: -5,
                left: -3,
                right: -3,
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),

              // 1. Glowing Laser Trail connecting selected tiles and following finger
              if (_selectedTiles.isNotEmpty)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ScrambleLaserTrailPainter(
                      points: selectedCenters,
                      currentPoint: _currentDragPoint,
                      color: const Color(0xFFFFD54F),
                    ),
                  ),
                ),

              // 2. Solid 2.5D Extruded Blocks with top highlight & bottom depth bevel
              for (int c = 0; c < numCols; c++)
                for (int k = 0; k < _columns[c].length; k++)
                  _buildAnimatedTileItem(
                    tile: _columns[c][k],
                    c: c,
                    k: k,
                    maxRows: maxRows,
                    tileSize: tileSize,
                    spacing: spacing,
                  ),
            ],
          ),
        ),
      ),
    );
  }

  /// Single solid 2.5D chunky block with top highlight, front face, and extruded bottom depth
  Widget _buildAnimatedTileItem({
    required ScrambleTile tile,
    required int c,
    required int k,
    required int maxRows,
    required double tileSize,
    required double spacing,
  }) {
    final step = tileSize + spacing;
    final double left = c * step;
    final int row = maxRows - 1 - k;
    final double top = row * step;

    final bool isSelected = tile.isSelected;
    final bool isHinted = _hintedTileIds.contains(tile.id);

    // 2.5D Physical Depth & Corner Chamfer
    const double depth = 5.0;
    const double cornerRadius = 8.0;

    return AnimatedPositioned(
      key: ValueKey(tile.id),
      duration: const Duration(milliseconds: 320),
      curve: Curves.bounceOut,
      left: left,
      top: top,
      child: AnimatedBuilder(
        animation: _hintPulseAnimation,
        builder: (context, child) {
          final double currentScale = isSelected
              ? 1.06
              : (isHinted ? _hintPulseAnimation.value : 1.0);
          return Transform.scale(
            scale: currentScale,
            child: child,
          );
        },
        child: Container(
          width: tileSize,
          height: tileSize,
          decoration: BoxDecoration(
            // Extruded 2.5D base color (solid bottom shelf)
            color: isSelected
                ? const Color(0xFFC76A00)
                : (isHinted
                    ? const Color(0xFF00796B)
                    : const Color(0xFF14520A)),
            borderRadius: BorderRadius.circular(cornerRadius),
            boxShadow: [
              // Bottom drop shadow on the table/floor
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.38),
                offset: const Offset(0, 3.5),
                blurRadius: 3.0,
              ),
              // Radiant golden aura when actively selected
              if (isSelected)
                BoxShadow(
                  color: const Color(0xFFFFB300).withValues(alpha: 0.65),
                  blurRadius: 14,
                  spreadRadius: 2,
                ),
              // Vibrant Electric Emerald / Cyan pulse aura when hinted!
              if (isHinted)
                BoxShadow(
                  color: const Color(0xFF00E676).withValues(alpha: 0.85),
                  blurRadius: 18,
                  spreadRadius: 3.5,
                ),
            ],
          ),
          child: Column(
            children: [
              // 2.5D Top/Front Face
              Container(
                height: tileSize - depth,
                width: tileSize,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(cornerRadius),
                    topRight: Radius.circular(cornerRadius),
                    bottomLeft: Radius.circular(cornerRadius * 0.75),
                    bottomRight: Radius.circular(cornerRadius * 0.75),
                  ),
                  gradient: isSelected
                      ? const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFFFFF176),
                            Color(0xFFFFD54F),
                            Color(0xFFFF9800),
                          ],
                        )
                      : (isHinted
                          ? const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xFF69F0AE),
                                Color(0xFF00E676),
                                Color(0xFF00B0FF),
                              ],
                            )
                          : const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xFF5CD834),
                                Color(0xFF38B81E),
                                Color(0xFF289914),
                              ],
                            )),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFFFFFDE7).withValues(alpha: 0.85)
                        : (isHinted
                            ? const Color(0xFFE0F7FA)
                            : const Color(0xFF9EFF6B).withValues(alpha: 0.65)),
                    width: (isSelected || isHinted) ? 2.0 : 1.2,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Top highlight bevel line
                    Positioned(
                      top: 2,
                      left: 5,
                      right: 5,
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.white.withValues(alpha: 0.7)
                              : (isHinted
                                  ? Colors.white.withValues(alpha: 0.85)
                                  : const Color(0xFFB9FF8F).withValues(alpha: 0.75)),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      tile.letter,
                      style: GoogleFonts.fredoka(
                        fontSize: (tileSize * 0.52).clamp(18.0, 30.0),
                        fontWeight: FontWeight.w900,
                        color: (isSelected || isHinted)
                            ? const Color(0xFF00332C)
                            : Colors.white,
                        shadows: [
                          Shadow(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.45)
                                : (isHinted
                                    ? Colors.white.withValues(alpha: 0.5)
                                    : const Color(0xFF114207)),
                            offset: const Offset(0, 2.2),
                            blurRadius: 1.0,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // The remaining bottom height is filled by the parent container's solid 2.5D base color!
            ],
          ),
        ),
      ),
    );
  }

  /// Flying word pill animation layer (Image 3)
  Widget _buildFlyingWordOverlay() {
    return AnimatedBuilder(
      animation: _flyingWordAnimation,
      builder: (context, _) {
        final progress = _flyingWordAnimation.value;
        final curX = _flyingWordStart.dx +
            (_flyingWordEnd.dx - _flyingWordStart.dx) * progress;
        final curY = _flyingWordStart.dy +
            (_flyingWordEnd.dy - _flyingWordStart.dy) * progress;
        final scale = 1.15 - (0.25 * progress);

        return Positioned(
          left: curX - 50,
          top: curY - 20,
          child: Transform.scale(
            scale: scale,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF29B6F6), Color(0xFF0288D1)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0288D1).withValues(alpha: 0.6),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Text(
                _flyingWordText,
                style: GoogleFonts.fredoka(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Interactive Kitty Mascot with dynamic emotional animations
  Widget _buildKittyMascotWidget() {
    return AnimatedBuilder(
      animation: _kittyAnimController,
      builder: (context, child) {
        final double dy = _kittyMood == 'happy'
            ? math.sin(_kittyAnimController.value * math.pi * 3) * 6
            : _kittyBounceAnimation.value;
        final double angle = _kittyMood == 'sad'
            ? math.sin(_kittyAnimController.value * math.pi * 4) * 0.08
            : _kittyRotateAnimation.value;

        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.rotate(
            angle: angle,
            child: child,
          ),
        );
      },
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => _kittyMood = 'happy');
          AudioHelper().playScrambleKitty();
          _kittyAnimController.forward(from: 0.0);
          Future.delayed(const Duration(milliseconds: 1400), () {
            if (mounted && _kittyMood == 'happy') {
              setState(() => _kittyMood = 'idle');
            }
          });
        },
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _kittyMood == 'happy'
                ? const [Color(0xFFFF80AB), Color(0xFFFF4081)]
                : _kittyMood == 'sad'
                    ? const [Color(0xFF78909C), Color(0xFF546E7A)]
                    : const [Color(0xFFFFB74D), Color(0xFFFF9800)],
          ),
          border: Border.all(
            color: Colors.white,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: (_kittyMood == 'happy'
                      ? const Color(0xFFFF4081)
                      : const Color(0xFFFF9800))
                  .withValues(alpha: 0.5),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            _kittyMood == 'happy'
                ? '😻'
                : _kittyMood == 'sad'
                    ? '😿'
                    : '🐱',
            style: const TextStyle(fontSize: 20),
          ),
        ),
      ),
    )
    );
  }

  /// Juicy Combo / Praise Popups (PURR-FECT!, SWEET!, etc.)
  Widget _buildPraisePopup() {
    return AnimatedBuilder(
      animation: _praiseAnimController,
      builder: (context, child) {
        if (_praiseAnimController.value == 0 ||
            _praiseAnimController.value == 1) {
          return const SizedBox.shrink();
        }
        return Transform.translate(
          offset: Offset(0, _praiseFloatAnimation.value),
          child: Transform.scale(
            scale: _praiseScaleAnimation.value,
            child: Opacity(
              opacity: _praiseOpacityAnimation.value.clamp(0.0, 1.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFFFD54F),
                      Color(0xFFFF9800),
                      Color(0xFFFF5722),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF9800).withValues(alpha: 0.7),
                      blurRadius: 20,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Text(
                  _currentPraiseText ?? '',
                  style: GoogleFonts.fredoka(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 1.5,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        offset: const Offset(0, 2),
                        blurRadius: 4,
                      ),
                    ],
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

/// Particle model for word solve starbursts
class _ScrambleBurstParticle {
  final double x;
  final double y;
  final double vx;
  final double vy;
  final double size;
  final Color color;
  final bool isStar;
  final double rotationSpeed;

  _ScrambleBurstParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.isStar,
    required this.rotationSpeed,
  });
}

/// CustomPainter for sparkling confetti and stars burst
class _ScrambleBurstPainter extends CustomPainter {
  final List<_ScrambleBurstParticle> particles;
  final double progress;

  _ScrambleBurstPainter({
    required this.particles,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty) return;
    final alpha = (1.0 - progress).clamp(0.0, 1.0);
    final gravity = 280.0 * progress * progress;

    for (final p in particles) {
      final curX = p.x + p.vx * progress;
      final curY = p.y + p.vy * progress + gravity;
      final paint = Paint()
        ..color = p.color.withValues(alpha: alpha)
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(curX, curY);
      canvas.rotate(progress * p.rotationSpeed * math.pi);

      if (p.isStar) {
        final path = Path();
        final s = p.size;
        path.moveTo(0, -s);
        path.quadraticBezierTo(0, 0, s, 0);
        path.quadraticBezierTo(0, 0, 0, s);
        path.quadraticBezierTo(0, 0, -s, 0);
        path.quadraticBezierTo(0, 0, 0, -s);
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ScrambleBurstPainter oldDelegate) => true;
}

/// Glowing neon laser beam trail connecting tiles while swiping
class _ScrambleLaserTrailPainter extends CustomPainter {
  final List<Offset> points;
  final Offset? currentPoint;
  final Color color;

  _ScrambleLaserTrailPainter({
    required this.points,
    required this.currentPoint,
    this.color = const Color(0xFFFFD54F),
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final allPoints = List<Offset>.from(points);
    if (currentPoint != null) {
      allPoints.add(currentPoint!);
    }

    if (allPoints.length < 2) return;

    final path = Path();
    path.moveTo(allPoints.first.dx, allPoints.first.dy);
    for (int i = 1; i < allPoints.length; i++) {
      path.lineTo(allPoints[i].dx, allPoints[i].dy);
    }

    // Outer neon glow
    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawPath(path, glowPaint);

    // Medium vivid core
    final midPaint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, midPaint);

    // Inner bright white laser core
    final corePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, corePaint);

    // Live touch point halo
    if (currentPoint != null) {
      final pointGlow = Paint()
        ..color = const Color(0xFFFFE082).withValues(alpha: 0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(currentPoint!, 10, pointGlow);
      final pointDot = Paint()..color = Colors.white;
      canvas.drawCircle(currentPoint!, 5, pointDot);
    }
  }

  @override
  bool shouldRepaint(covariant _ScrambleLaserTrailPainter oldDelegate) => true;
}
