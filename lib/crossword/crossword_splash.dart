import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'crossword_background.dart';
import 'crossword_home.dart';
import 'crossword_logo.dart';
import 'crossword_level_service.dart';

class CrosswordSplashScreen extends StatefulWidget {
  const CrosswordSplashScreen({super.key});

  @override
  State<CrosswordSplashScreen> createState() => _CrosswordSplashScreenState();
}

class _CrosswordSplashScreenState extends State<CrosswordSplashScreen> {
  double _progress = 0.0;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    // Prefetch level immediately while showing splash animation
    CrosswordLevelService.fetchLevel();
    _startLoading();
  }

  void _startLoading() {
    Future.delayed(const Duration(milliseconds: 100), _updateProgress);
  }

  Future<void> _updateProgress() async {
    if (!mounted || _isNavigating) return;
    if (_progress >= 1.0) {
      _isNavigating = true;
      // Ensure backend level sync completes or gracefully falls back within 2s
      await CrosswordLevelService.ensureLatestLevel(
        timeout: const Duration(seconds: 2),
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 400),
          pageBuilder: (_, __, ___) => const CrosswordHomeScreen(),
          transitionsBuilder: (_, animation, __, child) {
            return FadeTransition(
              opacity: animation,
              child: child,
            );
          },
        ),
      );
    } else {
      setState(() {
        _progress = (_progress + 0.06).clamp(0.0, 1.0);
      });
      Future.delayed(const Duration(milliseconds: 90), _updateProgress);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CrosswordNatureBackground(
        child: Positioned.fill(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double maxW = constraints.maxWidth;
                final double maxH = constraints.maxHeight;
                final bool isUltraNarrow = maxW < 310;
                final bool isNarrow = maxW < 360;
                final bool isShort = maxH < 540;
                final double horizontalPad =
                    isUltraNarrow ? 14.0 : (isNarrow ? 18.0 : 24.0);
                final double logoSize = math
                    .min(maxW * 0.56, maxH * 0.30)
                    .clamp(124.0, 220.0);
                final double cardWidth =
                    (maxW - horizontalPad * 2).clamp(200.0, 300.0);

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: horizontalPad),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: maxH),
                    child: IntrinsicHeight(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Spacer(),

                              // Center Logo + Brand Text + 3D Loading Bar
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // 3D Crossword Logo
                                  CrosswordLogo(size: logoSize),

                                  SizedBox(height: isShort ? 16 : 24),

                                  // Brand Titles
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'CROSSWORD',
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: isNarrow ? 28 : 34,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        letterSpacing: isNarrow ? 3.2 : 4.5,
                                        shadows: const [
                                          Shadow(
                                            color: Color(0xFF00E676),
                                            blurRadius: 20,
                                          ),
                                          Shadow(
                                            color: Colors.black87,
                                            offset: Offset(0, 3),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 6),

                                  Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isNarrow ? 10 : 14,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.35),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: const Color(0xFFFFB74D)
                                            .withValues(alpha: 0.4),
                                        width: 1,
                                      ),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'CONNECT & WORDQUEST',
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: isNarrow ? 10.5 : 12,
                                          fontWeight: FontWeight.w900,
                                          color: const Color(0xFF69F0AE),
                                          letterSpacing: isNarrow ? 1.8 : 2.5,
                                        ),
                                      ),
                                    ),
                                  ),

                                  SizedBox(height: isShort ? 22 : 34),

                                  // 3D Neon Forest Loading Bar Card
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(26),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                          sigmaX: 14, sigmaY: 14),
                                      child: Container(
                                        width: cardWidth,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: isNarrow ? 16 : 22,
                                          vertical: isShort ? 14 : 18,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.45),
                                          borderRadius:
                                              BorderRadius.circular(26),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.20),
                                            width: 1.4,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFFFF9100)
                                                  .withValues(alpha: 0.2),
                                              blurRadius: 18,
                                              spreadRadius: 1,
                                            ),
                                          ],
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Flexible(
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Text(
                                                      'GATHERING WORDS...',
                                                      maxLines: 1,
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize:
                                                            isNarrow ? 11 : 12,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        letterSpacing: isNarrow
                                                            ? 1.0
                                                            : 1.5,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  '${(_progress * 100).toInt()}%',
                                                  style: TextStyle(
                                                    color:
                                                        const Color(0xFFFFD54F),
                                                    fontSize:
                                                        isNarrow ? 12 : 13,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            Container(
                                              width: double.infinity,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withValues(alpha: 0.12),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Align(
                                                alignment: Alignment.centerLeft,
                                                child: FractionallySizedBox(
                                                  widthFactor: _progress,
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      gradient:
                                                          const LinearGradient(
                                                        colors: [
                                                          Color(0xFF00E676),
                                                          Color(0xFF00A859),
                                                        ],
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              10),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: const Color(
                                                                  0xFF00E676)
                                                              .withValues(
                                                                  alpha: 0.6),
                                                          blurRadius: 8,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const Spacer(),

                              // Bottom Company Pill
                              Padding(
                                padding: EdgeInsets.only(
                                  top: 12,
                                  bottom: isShort ? 14 : 24,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                        sigmaX: 10, sigmaY: 10),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isNarrow ? 12 : 16,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.15),
                                          width: 1,
                                        ),
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          "WebEarl Technologies Pvt Ltd",
                                          maxLines: 1,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: isNarrow ? 11.5 : 13,
                                            color: const Color(0xFFFFD54F),
                                            fontWeight: FontWeight.w700,
                                            letterSpacing:
                                                isNarrow ? 0.8 : 1.1,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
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
        ),
      ),
    );
  }
}
