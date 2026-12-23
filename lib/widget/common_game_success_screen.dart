// ignore_for_file: avoid_print
import 'dart:math' as math;
import 'dart:ui';
import 'package:confetti/confetti.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:word_puzzle/view/ad_show.dart';
import 'package:word_puzzle/widget/app_3d_button.dart';
import 'package:word_puzzle/widget/coin_container.dart';
import 'package:word_puzzle/widget/coin_service.dart';
import 'package:word_puzzle/widget/sound.dart';

/// Reusable 3D Animated Success & Victory/Defeat Screen for all 4 games
/// (Wordix, Crossword, Word Scramble, Balloon Rescue)
class CommonGameSuccessScreen extends StatefulWidget {
  final int level;
  final int coinsEarned;
  final bool isWin;
  final Widget background;
  final Color primaryColor;
  final Color accentColor;
  final Color darkAuraColor;
  final Future<void> Function()? onCompleteLevel;
  final Future<void> Function() onNextLevel;
  final VoidCallback onHome;
  final String? customSubTitle;
  final String? loseReason;
  final int requiredCoins;
  final bool alreadyCredited;

  const CommonGameSuccessScreen({
    super.key,
    required this.level,
    this.coinsEarned = 3,
    this.isWin = true,
    required this.background,
    required this.primaryColor,
    required this.accentColor,
    required this.darkAuraColor,
    this.onCompleteLevel,
    required this.onNextLevel,
    required this.onHome,
    this.customSubTitle,
    this.loseReason,
    this.requiredCoins = 4,
    this.alreadyCredited = false,
  });

  @override
  State<CommonGameSuccessScreen> createState() =>
      _CommonGameSuccessScreenState();
}

class _CommonGameSuccessScreenState extends State<CommonGameSuccessScreen>
    with TickerProviderStateMixin {
  late final ConfettiController _confettiController;
  late final AnimationController _floatController;
  late final AnimationController _bounceController;
  late final AnimationController _flyCoinController;
  late final Animation<double> _floatAnimation;
  late final Animation<double> _bounceAnimation;

  final GlobalKey _topCoinKey = GlobalKey();
  final GlobalKey _rewardBadgeKey = GlobalKey();
  List<_FlyingCoinParticle> _flyingCoins = [];
  bool _isCoinFlying = false;
  bool _coinsAwarded = false;
  bool _hasTriggeredFlyAnim = false;
  bool _isNextButtonTapped = false;
  int _pendingVisualCoins = 0;

  @override
  void initState() {
    super.initState();

    // Confetti
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 4));
    if (widget.isWin) {
      _confettiController.play();
    }

    // Float Animation for 3D Coin Badge
    _floatController = AnimationController(
      duration: const Duration(milliseconds: 2200),
      vsync: this,
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: 0, end: -14).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );

    // Bounce Animation for Reward Badge
    _bounceController = AnimationController(
      duration: const Duration(milliseconds: 1400),
      vsync: this,
    )..repeat(reverse: true);

    _bounceAnimation = Tween<double>(begin: 1.0, end: 1.06).animate(
      CurvedAnimation(parent: _bounceController, curve: Curves.easeInOut),
    );

    // Flying Coins Controller
    _flyCoinController = AnimationController(
      duration: const Duration(milliseconds: 1100),
      vsync: this,
    );

    if (widget.alreadyCredited) {
      _coinsAwarded = true;
    }
    if (widget.coinsEarned > 0) {
      _pendingVisualCoins = widget.coinsEarned;
      if (!widget.alreadyCredited) {
        _ensureCoinsAwarded(animated: false);
      }
    }

    // Save and advance level (skip if already credited & saved before navigating here)
    if (!widget.alreadyCredited && widget.isWin && widget.onCompleteLevel != null) {
      widget.onCompleteLevel!();
    }

    // Sound and Coin animation
    if (widget.isWin) {
      AudioHelper().playWinnerSound();
    } else {
      AudioHelper().playNotFoundSound();
    }
    if (widget.coinsEarned > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 400), () {
          if (mounted && !_hasTriggeredFlyAnim) {
            _triggerFlyingCoinsAnimation();
          }
        });
      });
    }
  }

  void _ensureCoinsAwarded({bool animated = false}) {
    if (widget.alreadyCredited || _coinsAwarded) {
      _coinsAwarded = true;
      return;
    }
    _coinsAwarded = true;
    if (widget.coinsEarned > 0) {
      try {
        final coinProvider = Provider.of<CoinProvider>(context, listen: false);
        coinProvider.addCoins(
          widget.coinsEarned,
          isWinner: animated,
          instant: !animated,
        );
        debugPrint(
            "🪙 [CommonGameSuccessScreen] Awarded ${widget.coinsEarned} coins! (isWin: ${widget.isWin}, animated: $animated) New balance: ${coinProvider.coins}");
      } catch (e) {
        debugPrint("Error awarding coins: $e");
      }
    }
  }

  void _triggerFlyingCoinsAnimation() {
    if (_hasTriggeredFlyAnim) return;
    _hasTriggeredFlyAnim = true;

    final RenderBox? coinBox =
        _topCoinKey.currentContext?.findRenderObject() as RenderBox?;
    final RenderBox? badgeBox =
        _rewardBadgeKey.currentContext?.findRenderObject() as RenderBox?;
    final screenSize = MediaQuery.of(context).size;

    final Offset target = coinBox != null
        ? coinBox.localToGlobal(Offset.zero) +
            Offset(coinBox.size.width / 2, coinBox.size.height / 2)
        : Offset(screenSize.width - 55, 45);

    final Offset start = badgeBox != null
        ? badgeBox.localToGlobal(Offset.zero) +
            Offset(badgeBox.size.width / 2, badgeBox.size.height / 2)
        : Offset(screenSize.width / 2, screenSize.height * 0.48);

    final random = math.Random();
    _flyingCoins = List.generate(8, (index) {
      return _FlyingCoinParticle(
        start: start,
        target: target,
        delay: index * 0.055,
        curveFactor: (random.nextDouble() - 0.5) * 85,
      );
    });

    setState(() {
      _isCoinFlying = true;
    });

    AudioHelper().playMoneySound();
    HapticFeedback.mediumImpact();

    _flyCoinController.forward(from: 0.0).then((_) async {
      if (!mounted) {
        _ensureCoinsAwarded(animated: false);
        return;
      }
      HapticFeedback.heavyImpact();
      AudioHelper().playMoneySound();
      _ensureCoinsAwarded(animated: true);
      setState(() {
        _isCoinFlying = false;
        _pendingVisualCoins = 0;
      });
    });
  }

  Future<void> _checkConnectivityAndAddCoins() async {
    // Coins already safely awarded locally in _triggerCoinAnimation
  }

  void _handleNextLevel() async {
    _ensureCoinsAwarded(animated: false);
    if (_pendingVisualCoins != 0 && mounted) {
      setState(() => _pendingVisualCoins = 0);
    }
    if (_isNextButtonTapped) return;
    setState(() => _isNextButtonTapped = true);

    try {
      final coinProvider = Provider.of<CoinProvider>(context, listen: false);
      if (coinProvider.coins < widget.requiredCoins) {
        setState(() => _isNextButtonTapped = false);
        _showInsufficientCoinsDialog();
        return;
      }

      // Smooth spinner delay
      await Future.delayed(const Duration(milliseconds: 350));
      await coinProvider.undoCoins(widget.requiredCoins);
      AudioHelper().playMoneySound();
      Fluttertoast.showToast(
        msg: widget.isWin
            ? "${widget.requiredCoins} coins deducted to start the game"
            : "${widget.requiredCoins} coins deducted to retry",
      );

      if (mounted) {
        AudioHelper().stopWinnerOrNotFoundSound();
        await widget.onNextLevel();
      }
    } catch (e) {
      debugPrint("Error starting next level: $e");
    } finally {
      if (mounted) {
        setState(() => _isNextButtonTapped = false);
      }
    }
  }

  void _showInsufficientCoinsDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final double screenWidth = MediaQuery.sizeOf(dialogContext).width;
        final bool isNarrow = screenWidth < 360;
        final bool stackButtons = screenWidth < 340;

        final returnBtn = App3DButton(
          height: 48,
          width: double.infinity,
          color: Colors.white.withValues(alpha: 0.15),
          topHighlightColor: Colors.white.withValues(alpha: 0.25),
          shadowColor: Colors.black45,
          onPressed: () => Navigator.pop(dialogContext),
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
          color: widget.primaryColor,
          topHighlightColor: widget.accentColor,
          shadowColor: widget.primaryColor.withValues(alpha: 0.4),
          onPressed: () {
            Navigator.pop(dialogContext);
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
                    color: widget.darkAuraColor.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: widget.primaryColor.withValues(alpha: 0.5),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: widget.primaryColor.withValues(alpha: 0.25),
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
                                color:
                                    widget.primaryColor.withValues(alpha: 0.5),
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
                          widget.isWin
                              ? 'You need ${widget.requiredCoins} coins to start the next puzzle.\nWatch a quick ad to claim free bonus coins!'
                              : 'You need ${widget.requiredCoins} coins to retry this puzzle.\nWatch a quick ad to claim free bonus coins!',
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

  @override
  void dispose() {
    _ensureCoinsAwarded(animated: false);
    AudioHelper().stopWinnerOrNotFoundSound();
    _confettiController.dispose();
    _floatController.dispose();
    _bounceController.dispose();
    _flyCoinController.dispose();
    super.dispose();
  }

  Widget _buildFlyingCoinsOverlay() {
    if (!_isCoinFlying || _flyingCoins.isEmpty) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: _flyCoinController,
      builder: (context, _) {
        final t = _flyCoinController.value;
        return IgnorePointer(
          child: Stack(
            children: _flyingCoins.map((coin) {
              final progress =
                  ((t - coin.delay) / (1.0 - coin.delay)).clamp(0.0, 1.0);
              if (progress <= 0.0 || progress >= 1.0) {
                return const SizedBox.shrink();
              }

              final curvedP = Curves.easeInOutCubic.transform(progress);
              final arc = math.sin(progress * math.pi) * coin.curveFactor;

              final curX = coin.start.dx +
                  (coin.target.dx - coin.start.dx) * curvedP +
                  arc;
              final curY =
                  coin.start.dy + (coin.target.dy - coin.start.dy) * curvedP;

              final scale = (1.35 - progress * 0.55).clamp(0.6, 1.4);
              final opacity = (progress < 0.85)
                  ? 1.0
                  : ((1.0 - progress) / 0.15).clamp(0.0, 1.0);
              final rotation = progress * math.pi * 3;

              return Positioned(
                left: curX - 16,
                top: curY - 16,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    child: Transform.rotate(
                      angle: rotation,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFFD700)
                                  .withValues(alpha: 0.65),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/coin.png',
                          width: 32,
                          height: 32,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.monetization_on_rounded,
                            color: Color(0xFFFFD700),
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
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
        _ensureCoinsAwarded(animated: false);
        if (_pendingVisualCoins != 0 && mounted) {
          setState(() => _pendingVisualCoins = 0);
        }
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Background
            widget.background,

            // 1. Confetti
            if (widget.isWin)
              Align(
                alignment: Alignment.topCenter,
                child: ConfettiWidget(
                  confettiController: _confettiController,
                  blastDirectionality: BlastDirectionality.explosive,
                  shouldLoop: false,
                  colors: const [
                    Color(0xFFFFD700),
                    Color(0xFFFF9100),
                    Color(0xFFFF4081),
                    Color(0xFF00E676),
                    Color(0xFF00E5FF),
                    Color(0xFFAB47BC),
                    Colors.white,
                  ],
                  numberOfParticles: 55,
                  maxBlastForce: 65,
                  minBlastForce: 25,
                  gravity: 0.28,
                ),
              ),

            // 2. Main Foreground UI
            SafeArea(
              child: Column(
                children: [
                  // Top Bar
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isUltraNarrow ? 10.0 : 16.0,
                      vertical: isNarrow ? 6.0 : 10.0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Transform.scale(
                          scale: isUltraNarrow
                              ? 0.85
                              : (isNarrowTop ? 0.92 : 1.0),
                          alignment: Alignment.centerRight,
                          child: Container(
                            key: _topCoinKey,
                            child: CoinBalanceWidget(
                              pendingVisualCoins: _pendingVisualCoins,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Middle Content (Single-Screen Fit + Scrollable on Ultra-Short)
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final double maxW = constraints.maxWidth;
                        final double maxH = constraints.maxHeight;
                        final bool isShort = maxH < 540;
                        final bool isCompactH = maxH < 640;
                        final double horizontalPad = isUltraNarrow
                            ? 14.0
                            : (isNarrow ? 18.0 : 24.0);
                        final double buttonWidth =
                            (maxW - horizontalPad * 2).clamp(180.0, 360.0);
                        final double coinAuraSize = math
                            .min(maxW * 0.44, maxH * 0.24)
                            .clamp(108.0, 176.0);
                        final double coinCircleSize = coinAuraSize * 0.72;
                        final double coinImgSize = coinCircleSize * 0.52;
                        final double titleSize = isUltraNarrow
                            ? 34.0
                            : (isNarrow || isShort ? 38.0 : 46.0);
                        final double nextBtnHeight = isShort ? 48.0 : 56.0;
                        final double homeBtnHeight = isShort ? 44.0 : 50.0;

                        return SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPad,
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: maxH,
                            ),
                            child: IntrinsicHeight(
                              child: Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 440),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(height: isShort ? 4 : 8),

                                      // 3D CONGRATS! / TRY AGAIN!
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            Text(
                                              widget.isWin
                                                  ? 'CONGRATS!'
                                                  : 'TRY AGAIN!',
                                              maxLines: 1,
                                              style: GoogleFonts.fredoka(
                                                fontSize: titleSize,
                                                fontWeight: FontWeight.w900,
                                                color: widget.isWin
                                                    ? widget.accentColor
                                                    : const Color(0xFFFF5252),
                                                shadows: [
                                                  BoxShadow(
                                                    color: (widget.isWin
                                                            ? widget.primaryColor
                                                            : const Color(
                                                                0xFFFF5252))
                                                        .withValues(alpha: 0.7),
                                                    blurRadius: 24,
                                                    offset: const Offset(0, 4),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Text(
                                              widget.isWin
                                                  ? 'CONGRATS!'
                                                  : 'TRY AGAIN!',
                                              maxLines: 1,
                                              style: GoogleFonts.fredoka(
                                                fontSize: titleSize,
                                                fontWeight: FontWeight.w900,
                                                color: widget.isWin
                                                    ? const Color(0xFFFFD700)
                                                    : Colors.white,
                                                shadows: const [
                                                  Shadow(
                                                    color: Color(0xFFB78103),
                                                    offset: Offset(0, 4),
                                                    blurRadius: 0,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      const SizedBox(height: 8),

                                      // Level Pill
                                      Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: isNarrow ? 12 : 18,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: (widget.isWin
                                                  ? widget.primaryColor
                                                  : const Color(0xFFFF5252))
                                              .withValues(alpha: 0.20),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color: (widget.isWin
                                                    ? widget.primaryColor
                                                    : const Color(0xFFFF5252))
                                                .withValues(alpha: 0.55),
                                            width: 1.5,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: (widget.isWin
                                                      ? widget.primaryColor
                                                      : const Color(0xFFFF5252))
                                                  .withValues(alpha: 0.2),
                                              blurRadius: 10,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                widget.isWin
                                                    ? Icons.check_circle_rounded
                                                    : Icons.refresh_rounded,
                                                color: widget.isWin
                                                    ? const Color(0xFF00E676)
                                                    : const Color(0xFFFF5252),
                                                size: isNarrow ? 14 : 16,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                widget.isWin
                                                    ? 'LEVEL ${widget.level} COMPLETE'
                                                    : (widget.loseReason ??
                                                        'LEVEL ${widget.level} INCOMPLETE'),
                                                maxLines: 1,
                                                style: GoogleFonts.fredoka(
                                                  fontSize:
                                                      isNarrow ? 12.5 : 14,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing:
                                                      isNarrow ? 1.0 : 1.5,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                      if (widget.customSubTitle != null &&
                                          widget.customSubTitle!.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          widget.customSubTitle!,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.nunito(
                                            fontSize: isNarrow ? 13.5 : 15,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white
                                                .withValues(alpha: 0.85),
                                          ),
                                        ),
                                      ],

                                      SizedBox(
                                          height: isShort
                                              ? 14
                                              : (isCompactH ? 20 : 28)),
                                      Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Container(
                                            width: coinAuraSize,
                                            height: coinAuraSize,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: const Color(0xFFFFD700)
                                                  .withValues(alpha: 0.12),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFFFFD700)
                                                      .withValues(alpha: 0.3),
                                                  blurRadius: 50,
                                                  spreadRadius: 10,
                                                ),
                                              ],
                                            ),
                                          ),
                                          AnimatedBuilder(
                                            animation: _floatAnimation,
                                            builder: (context, child) {
                                              return Transform.translate(
                                                offset: Offset(
                                                    0, _floatAnimation.value),
                                                child: child,
                                              );
                                            },
                                            child: Container(
                                              width: coinCircleSize,
                                              height: coinCircleSize,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: const RadialGradient(
                                                  center: Alignment(-0.3, -0.3),
                                                  radius: 0.8,
                                                  colors: [
                                                    Color(0xFFFFF176),
                                                    Color(0xFFFFD700),
                                                    Color(0xFFFF8F00),
                                                  ],
                                                ),
                                                border: Border.all(
                                                  color:
                                                      const Color(0xFFFFE082),
                                                  width: isShort ? 4 : 5,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withValues(alpha: 0.5),
                                                    blurRadius: 20,
                                                    offset: const Offset(0, 10),
                                                  ),
                                                  BoxShadow(
                                                    color:
                                                        const Color(0xFFFFB300)
                                                            .withValues(
                                                                alpha: 0.6),
                                                    blurRadius: 24,
                                                    offset: const Offset(0, 6),
                                                  ),
                                                ],
                                              ),
                                              child: Center(
                                                child: Image.asset(
                                                  'assets/coin.png',
                                                  width: coinImgSize,
                                                  height: coinImgSize,
                                                  errorBuilder: (_, __, ___) =>
                                                      Icon(
                                                    Icons
                                                        .monetization_on_rounded,
                                                    color: Colors.white,
                                                    size: coinImgSize * 0.94,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),

                                      SizedBox(
                                          height:
                                              isShort ? 12 : (isCompactH ? 16 : 22)),

                                      // Reward Badge (+X COINS whenever coinsEarned > 0)
                                      AnimatedBuilder(
                                        animation: _bounceAnimation,
                                        builder: (context, child) {
                                          return Transform.scale(
                                            scale: _bounceAnimation.value,
                                            child: child,
                                          );
                                        },
                                        child: Container(
                                          key: _rewardBadgeKey,
                                          padding: EdgeInsets.symmetric(
                                            horizontal: isNarrow ? 20 : 28,
                                            vertical: isShort ? 7 : 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: widget.darkAuraColor,
                                            borderRadius:
                                                BorderRadius.circular(24),
                                            border: Border.all(
                                              color: widget.coinsEarned > 0
                                                  ? const Color(0xFFFFD700)
                                                  : Colors.white24,
                                              width: 2.5,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: (widget.coinsEarned > 0
                                                        ? const Color(
                                                            0xFFFFD700)
                                                        : Colors.black)
                                                    .withValues(
                                                        alpha:
                                                            widget.coinsEarned >
                                                                    0
                                                                ? 0.35
                                                                : 0.2),
                                                blurRadius: 20,
                                                offset: const Offset(0, 8),
                                              ),
                                            ],
                                          ),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (widget.coinsEarned > 0)
                                                  Icon(
                                                    Icons.add_rounded,
                                                    color:
                                                        const Color(0xFFFFD700),
                                                    size: isNarrow ? 20 : 24,
                                                  ),
                                                Text(
                                                  '${widget.coinsEarned} COINS',
                                                  maxLines: 1,
                                                  style: GoogleFonts.fredoka(
                                                    fontSize: isShort
                                                        ? 21
                                                        : (isNarrow ? 23 : 26),
                                                    fontWeight: FontWeight.w900,
                                                    color:
                                                        widget.coinsEarned > 0
                                                            ? const Color(
                                                                0xFFFFD700)
                                                            : Colors.white70,
                                                    letterSpacing: 1,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),

                                      SizedBox(
                                          height: isShort
                                              ? 16
                                              : (isCompactH ? 24 : 32)),
                                      App3DButton(
                                        width: buttonWidth,
                                        height: nextBtnHeight,
                                        color: widget.primaryColor,
                                        topHighlightColor: widget.accentColor,
                                        shadowColor: widget.primaryColor
                                            .withValues(alpha: 0.5),
                                        isLoading: _isNextButtonTapped,
                                        onPressed: () async {
                                          final connectivity =
                                              await Connectivity()
                                                  .checkConnectivity();
                                          if (connectivity.contains(
                                              ConnectivityResult.none)) {
                                            Fluttertoast.showToast(
                                                msg: "You're offline");
                                            return;
                                          }
                                          _handleNextLevel();
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  widget.isWin
                                                      ? Icons.play_arrow_rounded
                                                      : Icons.replay_rounded,
                                                  color: Colors.white,
                                                  size: isNarrow ? 26 : 32,
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  widget.isWin
                                                      ? 'NEXT LEVEL'
                                                      : 'TRY AGAIN',
                                                  maxLines: 1,
                                                  style: GoogleFonts.fredoka(
                                                    fontSize: isNarrow
                                                        ? 18
                                                        : (isShort ? 20 : 22),
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing:
                                                        isNarrow ? 1.4 : 2,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),

                                      SizedBox(height: isShort ? 10 : 14),

                                      // 3D HOME Button
                                      App3DButton(
                                        width: buttonWidth,
                                        height: homeBtnHeight,
                                        color: widget.darkAuraColor,
                                        topHighlightColor: widget.darkAuraColor
                                            .withValues(alpha: 0.8),
                                        shadowColor: Colors.black,
                                        borderColor: const Color(0xFFFFD54F)
                                            .withValues(alpha: 0.4),
                                        onPressed: () {
                                          _ensureCoinsAwarded(animated: false);
                                          if (_pendingVisualCoins != 0 &&
                                              mounted) {
                                            setState(
                                                () => _pendingVisualCoins = 0);
                                          }
                                          AudioHelper()
                                              .stopWinnerOrNotFoundSound();
                                          widget.onHome();
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.home_rounded,
                                                  color:
                                                      const Color(0xFFFFD54F),
                                                  size: isNarrow ? 20 : 24,
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'HOME',
                                                  maxLines: 1,
                                                  style: GoogleFonts.fredoka(
                                                    fontSize:
                                                        isNarrow ? 16 : 18,
                                                    fontWeight: FontWeight.w900,
                                                    color: Colors.white,
                                                    letterSpacing: 1.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),

                                      SizedBox(height: isShort ? 12 : 20),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // 3. Flying Coins Animation Overlay
            _buildFlyingCoinsOverlay(),
          ],
        ),
      ),
    );
  }
}

class _FlyingCoinParticle {
  final Offset start;
  final Offset target;
  final double delay;
  final double curveFactor;

  _FlyingCoinParticle({
    required this.start,
    required this.target,
    required this.delay,
    required this.curveFactor,
  });
}
