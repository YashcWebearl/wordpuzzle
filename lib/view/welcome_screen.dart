import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:word_puzzle/registration_page.dart';
import 'package:word_puzzle/view/google_signIn.dart';
import 'package:word_puzzle/widget/app_3d_button.dart';
import 'package:word_puzzle/widget/bg_container.dart';
import 'package:word_puzzle/widget/floating_words_background.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BackgroundContainer(
        child: Stack(
          children: [
            // 1. Cyber-Oceanic Dark Scrim
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF001428).withValues(alpha: 0.85),
                      const Color(0xFF030D1B).withValues(alpha: 0.90),
                      const Color(0xFF000814).withValues(alpha: 0.95),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),

            // 2. Animated Ambient Floating Words Background
            const FloatingWordsBackground(isWordix: true),

            // 3. Main Content
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double maxW = constraints.maxWidth;
                  final double maxH = constraints.maxHeight;
                  final bool isUltraNarrow = maxW < 310;
                  final bool isNarrow = maxW < 360;
                  final bool isShort = maxH < 560;
                  final double horizontalPad =
                      isUltraNarrow ? 14.0 : (isNarrow ? 20.0 : 28.0);
                  final double badgeSize = math
                      .min(maxW * 0.48, maxH * 0.27)
                      .clamp(112.0, 200.0);

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPad,
                      vertical: isShort ? 14.0 : 24.0,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (maxH - (isShort ? 28.0 : 48.0))
                            .clamp(0.0, double.infinity),
                      ),
                      child: IntrinsicHeight(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Animated 3D Glowing App Icon on Pearl White Glossy Badge
                                ScaleTransition(
                                  scale: _scaleAnimation,
                                  child: Container(
                                    width: badgeSize,
                                    height: badgeSize,
                                    padding:
                                        EdgeInsets.all(badgeSize * 0.10),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFFFFFFF),
                                          Color(0xFFF4F7FB),
                                          Color(0xFFE2E8F0),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 3.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF00E5FF)
                                              .withValues(alpha: 0.45),
                                          blurRadius: 36,
                                          spreadRadius: 6,
                                        ),
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.40),
                                          blurRadius: 20,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: ClipOval(
                                      child: Image.asset(
                                        'assets/icon/icon.png',
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ),

                                SizedBox(
                                    height: isShort ? 14 : (isNarrow ? 20 : 28)),

                                // Title & Subtitle Badge
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isNarrow ? 12 : 16,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFF00E5FF)
                                          .withValues(alpha: 0.3),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'WORDIX PUZZLE',
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: const Color(0xFF80DEEA),
                                        fontSize: isNarrow ? 11.5 : 13,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: isNarrow ? 2.2 : 3.0,
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 10),

                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Welcome!',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize:
                                          isShort ? 28 : (isNarrow ? 30 : 34),
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                      letterSpacing: 1.2,
                                      shadows: const [
                                        Shadow(
                                          color: Color(0xFF00E5FF),
                                          blurRadius: 18,
                                        ),
                                        Shadow(
                                          color: Colors.black54,
                                          offset: Offset(0, 3),
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 6),

                                Text(
                                  'Train your brain with word adventures',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: isNarrow ? 13.5 : 15,
                                    color: Colors.white.withValues(alpha: 0.75),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),

                                SizedBox(
                                    height: isShort ? 20 : (isNarrow ? 28 : 40)),

                                // 3D Glassmorphic Action Buttons Card
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(28),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                        sigmaX: 12, sigmaY: 12),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isNarrow ? 16 : 22,
                                        vertical: isShort ? 18 : 26,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(28),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.18),
                                          width: 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.35),
                                            blurRadius: 20,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          // 3D Login Button (Cyan / Ocean)
                                          App3DButton.cyan(
                                            text: 'LOGIN',
                                            icon: Icons.login_rounded,
                                            height: isShort ? 46 : 52,
                                            fontSize: isNarrow ? 14.5 : 16,
                                            borderRadius: 26.0,
                                            width: double.infinity,
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      const LoginScreen(
                                                          isRegistration: false),
                                                ),
                                              );
                                            },
                                          ),

                                          SizedBox(height: isShort ? 12 : 16),

                                          // 3D Registration Button (Emerald Green)
                                          App3DButton.green(
                                            text: 'CREATE ACCOUNT',
                                            icon: Icons.person_add_rounded,
                                            height: isShort ? 46 : 52,
                                            fontSize: isNarrow ? 14.5 : 16,
                                            borderRadius: 26.0,
                                            width: double.infinity,
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      const RegistrationScreen(),
                                                ),
                                              );
                                            },
                                          ),
                                        ],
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
          ],
        ),
      ),
    );
  }
}
