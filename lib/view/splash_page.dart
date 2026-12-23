import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:word_puzzle/view/welcome_screen.dart';
import 'package:word_puzzle/view/terms_policy_screen.dart';
import 'package:word_puzzle/widget/app_3d_button.dart';
import 'package:word_puzzle/widget/bg_container.dart';
import 'package:word_puzzle/widget/floating_words_background.dart';
import 'personal_ad_screen.dart';
import '../crossword/crossword_level_service.dart';
import '../scramble/scramble_level_service.dart';
import '../balloon_rescue/balloon_level_service.dart';
import '../services/daily_service.dart';
import '../services/game_reward_config_service.dart';
import '../services/game_words_service.dart';
import '../services/in_app_update_service.dart';
import '../widget/base_url.dart';
import '../widget/coin_service.dart';
import '../widget/get_level.dart';
import 'game_selection_screen.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  double _progress = 0.0;
  late final AnimationController _pulseController;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Check for Google Play Store In-App Updates (Official Play Core API)
    InAppUpdateService().checkForUpdate();

    // Fetch latest Wordix Hub reward config (5s timeout, cached offline fallback)
    GameRewardConfigService.instance.fetchConfig();

    _startLoading();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _startLoading() {
    Future.delayed(const Duration(milliseconds: 100), _updateProgress);
  }

  void _updateProgress() {
    if (!mounted) return;
    if (_progress >= 1.0) {
      _checkAppVersionAndNavigate();
    } else {
      setState(() {
        _progress = (_progress + 0.05).clamp(0.0, 1.0);
      });
      Future.delayed(const Duration(milliseconds: 100), _updateProgress);
    }
  }

  Future<String> getAppCode() async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    return packageInfo.buildNumber;
  }

  Future<void> _checkAppVersionAndNavigate() async {
    // 1. Google Play Store In-App Update check
    try {
      await InAppUpdateService().checkForUpdate();
    } catch (_) {}

    // 2. Old backend version API check commented out as requested:
    /*
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      _checkAuthAndNavigate();
      return;
    }
    try {
      String currentAppCode = await getAppCode();
      print('Current app code: $currentAppCode');
      final response = await http
          .get(Uri.parse('$LURL/api/user/slash/?gameName=Wordix'));
      print('API called for version check');
      print('status code:- ${response.statusCode}');
      print('body code:- ${response.body}');
      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        final String serverAppCode = jsonData['data']['app_code'] ?? "0";
        print('Server app code: $serverAppCode');
        if (serverAppCode == currentAppCode) {
          _checkAuthAndNavigate();
        } else {
          _showUpdateDialog();
        }
      } else {
        _checkAuthAndNavigate();
      }
    } catch (e) {
      print('Error during version check: $e');
      _checkAuthAndNavigate();
    }
    */

    // 3. Continue to navigation
    _checkAuthAndNavigate();
  }

  Future<void> _checkAuthAndNavigate() async {
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    print('Token is: $token');

    GameWordsService().fetchAndCacheLevels();

    Widget nextScreen;
    if (token != null && token.isNotEmpty) {
      if (mounted) {
        final coinProvider = Provider.of<CoinProvider>(context, listen: false);
        final localCoins = prefs.getInt('user_coins');

        if (localCoins == null || localCoins == 0) {
          // 🛡️ Safe Check: Fresh install, cache cleared, or 0 local coins
          // Fetch from backend first so we don't accidentally overwrite server with 0!
          await coinProvider.fetchCoinsFromBackend();
          final gameLevelProvider =
              Provider.of<GameLevelProvider>(context, listen: false);
          await Future.wait([
            gameLevelProvider.refresh(),
            CrosswordLevelService.fetchLevel(),
            ScrambleLevelService.fetchLevel(),
            BalloonLevelService.fetchLevel(),
          ]);
        } else {
          // 🚀 Local coins present! Initialize local & do single batch sync with replace API
          await coinProvider.initialize();

          if (prefs.getBool('pending_daily_sync') == true) {
            await coinProvider.fetchCoinsFromBackend();
            await prefs.setBool('pending_daily_sync', false);
          }

          final wordixGrid = prefs.getInt('lastGridSize') ?? 6;
          final wordixLvl = prefs.getInt('maxLevel_$wordixGrid') ?? 1;
          final crosswordLvl = prefs.getInt('crossword_level') ??
              prefs.getInt('crossword_current_level') ??
              1;
          final scrambleLvl = prefs.getInt('scramble_max_unlocked_level') ??
              prefs.getInt('scramble_current_level') ??
              1;
          final balloonLvl = prefs.getInt('balloon_max_unlocked_level') ??
              prefs.getInt('balloon_current_level') ??
              1;

          // Single API batch sync for coins and all 4 sub-games
          await coinProvider.syncCoinsToBackend(
            levels: {
              'wordix': wordixLvl,
              'crossword': crosswordLvl,
              'scramble': scrambleLvl,
              'balloon': balloonLvl,
            },
          );
        }
        DailyService().getDailyStatus();
      }
      final termsAccepted = prefs.getBool('terms_accepted') ?? true;
      final pendingPolicyType =
          prefs.getString('terms_policy_type') ?? 'terms_conditions';
      nextScreen = termsAccepted
          ? const GameSelectionScreen()
          : TermsAndPolicyScreen(
              policyType: pendingPolicyType,
              isRegistration: true,
            );
    } else {
      nextScreen = const WelcomeScreen();
    }

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => PersonalAdScreen(nextScreen: nextScreen),
        ),
      );
    }
  }

  void _showUpdateDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  color: const Color(0xFF041224).withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.25),
                      blurRadius: 28,
                      spreadRadius: 2,
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF00E5FF).withValues(alpha: 0.18),
                        border: Border.all(
                          color:
                              const Color(0xFF00E5FF).withValues(alpha: 0.45),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.system_update_rounded,
                        color: Color(0xFF00E5FF),
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'UPDATE REQUIRED',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1.2,
                        shadows: [
                          Shadow(
                            color: Colors.black54,
                            offset: Offset(0, 2),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'A brand new update with exciting levels and improvements is available!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 26),
                    App3DButton.cyan(
                      text: 'UPDATE NOW',
                      icon: Icons.download_rounded,
                      height: 48,
                      fontSize: 15,
                      borderRadius: 24.0,
                      width: double.infinity,
                      onPressed: () async {
                        final Uri url = Uri.parse(
                            'https://play.google.com/store/apps/details?id=com.wordix&hl=en');
                        if (await canLaunchUrl(url)) {
                          await launchUrl(url);
                        } else {
                          print('Could not launch $url');
                        }
                      },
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

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.sizeOf(context);
    final bool isUltraNarrow = screenSize.width < 310;
    final bool isNarrow = screenSize.width < 360;
    final bool isCompact = screenSize.height < 540;
    final bool isShort = screenSize.height < 640;

    final double logoSize = isCompact
        ? 124
        : (isShort ? 156 : (isUltraNarrow ? 156 : (isNarrow ? 180 : 210)));
    final double logoPadding = isCompact ? 14 : (isShort ? 18 : 22);
    final double spotlightSize = isNarrow ? 260 : 360;

    return Scaffold(
      body: BackgroundContainer(
        child: Stack(
          children: [
            // 1. Cosmic Deep Violet & Midnight Scrim (Distinct from blue for high contrast)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF1B0C36).withValues(alpha: 0.94),
                      const Color(0xFF100624).withValues(alpha: 0.96),
                      const Color(0xFF070210).withValues(alpha: 0.98),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),

            // Radial Ambient Spotlight behind the logo
            Positioned(
              top: screenSize.height * 0.14,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: spotlightSize,
                  height: spotlightSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFF7C4DFF).withValues(alpha: 0.35),
                        const Color(0xFF00E5FF).withValues(alpha: 0.18),
                        Colors.transparent,
                      ],
                      radius: 0.72,
                    ),
                  ),
                ),
              ),
            ),

            // 2. Ambient Floating Words Overlay
            const FloatingWordsBackground(
              isWordix: true,
              baseColor: Color(0xFFCE93D8),
              accentColor: Color(0xFFFFD54F),
            ),

            // 3. Main Center Content (Responsive Single-Screen Fit + Scrollable on Short Screens)
            Positioned.fill(
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.symmetric(
                        horizontal: isUltraNarrow ? 14 : 20,
                        vertical: isCompact ? 12 : 20,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (constraints.maxHeight -
                                  (isCompact ? 24 : 40))
                              .clamp(0.0, double.infinity),
                        ),
                        child: IntrinsicHeight(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 460),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const Spacer(),

                                  // Animated Logo
                                  ScaleTransition(
                                    scale: _scaleAnimation,
                                    child: Container(
                                      width: logoSize,
                                      height: logoSize,
                                      padding: EdgeInsets.all(logoPadding),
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
                                                .withValues(alpha: 0.50),
                                            blurRadius: 40,
                                            spreadRadius: 6,
                                          ),
                                          BoxShadow(
                                            color: const Color(0xFF7C4DFF)
                                                .withValues(alpha: 0.35),
                                            blurRadius: 28,
                                            spreadRadius: 2,
                                          ),
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.45),
                                            blurRadius: 22,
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

                                  SizedBox(height: isCompact ? 14 : 24),

                                  // Brand Title
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'WORDIX',
                                      style: TextStyle(
                                        fontSize: isCompact
                                            ? 26
                                            : (isNarrow ? 30 : 34),
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                        letterSpacing: 4.0,
                                        shadows: const [
                                          Shadow(
                                            color: Color(0xFF00E5FF),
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

                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'WORD SEARCH PUZZLE',
                                      style: TextStyle(
                                        fontSize: isNarrow ? 11.5 : 13,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFF80DEEA),
                                        letterSpacing: isNarrow ? 2.6 : 3.5,
                                      ),
                                    ),
                                  ),

                                  SizedBox(height: isCompact ? 18 : 32),

                                  // 3D Neon Loading Progress Bar Card
                                  ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 280),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(28),
                                      child: BackdropFilter(
                                        filter: ImageFilter.blur(
                                            sigmaX: 14, sigmaY: 14),
                                        child: Container(
                                          width: double.infinity,
                                          padding: EdgeInsets.symmetric(
                                            horizontal: isNarrow ? 18 : 22,
                                            vertical: isCompact ? 14 : 18,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withValues(alpha: 0.45),
                                            borderRadius:
                                                BorderRadius.circular(28),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.20),
                                              width: 1.4,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFF00E5FF)
                                                    .withValues(alpha: 0.15),
                                                blurRadius: 20,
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
                                                  const Text(
                                                    'LOADING...',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: 2.0,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${(_progress * 100).toInt()}%',
                                                    style: const TextStyle(
                                                      color: Color(0xFF00E5FF),
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 12),
                                              // Track with Neon Gradient Bar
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
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: FractionallySizedBox(
                                                    widthFactor: _progress,
                                                    child: Container(
                                                      decoration: BoxDecoration(
                                                        gradient:
                                                            const LinearGradient(
                                                          colors: [
                                                            Color(0xFF00E5FF),
                                                            Color(0xFF00E676),
                                                          ],
                                                        ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(10),
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: const Color(
                                                                    0xFF00E5FF)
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
                                  ),

                                  const Spacer(),
                                  SizedBox(height: isCompact ? 12 : 18),

                                  // Bottom Company Badge
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                          sigmaX: 10, sigmaY: 10),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.45),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.15),
                                            width: 1,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.4),
                                              blurRadius: 12,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            "WebEarl Technologies Pvt Ltd",
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: isNarrow ? 11.5 : 13,
                                              color: const Color(0xFFFFD54F),
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.1,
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
          ],
        ),
      ),
    );
  }
}
