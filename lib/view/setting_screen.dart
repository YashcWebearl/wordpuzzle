import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:word_puzzle/widget/app_3d_button.dart';
import 'package:word_puzzle/widget/bg_container.dart';
import 'package:word_puzzle/widget/floating_words_background.dart';
import 'package:word_puzzle/widget/sound.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool isSoundOn = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    await AudioHelper().initialize();
    if (mounted) {
      setState(() {
        isSoundOn = AudioHelper().isSoundOn;
      });
    }
  }

  Future<void> _toggleSound(bool value) async {
    setState(() {
      isSoundOn = value;
    });
    await AudioHelper().setSound(value);
    if (value) {
      // ONLY play sound when turned ON
      AudioHelper().playButtonSound();
    }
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
                      const Color(0xFF001428).withValues(alpha: 0.88),
                      const Color(0xFF030D1B).withValues(alpha: 0.92),
                      const Color(0xFF000814).withValues(alpha: 0.96),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),

            // 2. Ambient Floating Words Overlay
            const FloatingWordsBackground(isWordix: true),

            // 3. Main Content
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double maxW = constraints.maxWidth;
                  final double maxH = constraints.maxHeight;
                  final bool isUltraNarrow = maxW < 310;
                  final bool isNarrow = maxW < 360;
                  final bool isShort = maxH < 540;
                  final double closeSize = isNarrow ? 36.0 : 42.0;

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: maxH),
                      child: IntrinsicHeight(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: Column(
                              children: [
                                // Top Bar with 3D Close Button
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isNarrow ? 12.0 : 16.0,
                                    vertical: isShort ? 8.0 : 12.0,
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(width: closeSize),
                                      Expanded(
                                        child: Center(
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isNarrow ? 12 : 16,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withValues(alpha: 0.35),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                color: const Color(0xFF00E5FF)
                                                    .withValues(alpha: 0.3),
                                                width: 1.2,
                                              ),
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                'PREFERENCES',
                                                maxLines: 1,
                                                style: TextStyle(
                                                  color:
                                                      const Color(0xFF80DEEA),
                                                  fontSize:
                                                      isNarrow ? 10.5 : 12,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing:
                                                      isNarrow ? 1.5 : 2.2,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // Right: 3D Close Button
                                      App3DButton(
                                        width: closeSize,
                                        height: closeSize,
                                        borderRadius: closeSize / 2,
                                        depth: 3.5,
                                        gradientColors: const [
                                          Color(0xFFFF5252),
                                          Color(0xFFD50000),
                                        ],
                                        shadowColor: const Color(0xFF8B0000),
                                        glowColor: const Color(0xFFFF5252),
                                        child: Center(
                                          child: Icon(
                                            Icons.close_rounded,
                                            color: Colors.white,
                                            size: isNarrow ? 19 : 22,
                                          ),
                                        ),
                                        onPressed: () {
                                          Navigator.pop(context);
                                        },
                                      ),
                                    ],
                                  ),
                                ),

                                const Spacer(),

                                // Center Settings Card
                                Center(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isUltraNarrow ? 12.0 : 20.0,
                                    ),
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 380),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(32),
                                        child: BackdropFilter(
                                          filter: ImageFilter.blur(
                                              sigmaX: 16, sigmaY: 16),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: isNarrow ? 16 : 20,
                                              vertical: isShort ? 20 : 28,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withValues(alpha: 0.55),
                                              borderRadius:
                                                  BorderRadius.circular(32),
                                              border: Border.all(
                                                color: Colors.white
                                                    .withValues(alpha: 0.20),
                                                width: 1.5,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFF00E5FF)
                                                      .withValues(alpha: 0.15),
                                                  blurRadius: 24,
                                                  spreadRadius: 2,
                                                ),
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.5),
                                                  blurRadius: 20,
                                                  offset: const Offset(0, 10),
                                                ),
                                              ],
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                // Icon Badge
                                                Container(
                                                  width: isShort ? 56 : 68,
                                                  height: isShort ? 56 : 68,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    gradient:
                                                        const LinearGradient(
                                                      colors: [
                                                        Color(0xFF00E5FF),
                                                        Color(0xFF0091EA)
                                                      ],
                                                      begin: Alignment.topLeft,
                                                      end:
                                                          Alignment.bottomRight,
                                                    ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: const Color(
                                                                0xFF00E5FF)
                                                            .withValues(
                                                                alpha: 0.45),
                                                        blurRadius: 18,
                                                        spreadRadius: 2,
                                                      ),
                                                    ],
                                                  ),
                                                  child: Center(
                                                    child: Icon(
                                                      Icons.settings_rounded,
                                                      color: const Color(
                                                          0xFF021B2D),
                                                      size: isShort ? 30 : 36,
                                                    ),
                                                  ),
                                                ),

                                                SizedBox(
                                                    height: isShort ? 14 : 18),

                                                FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    'SETTINGS',
                                                    maxLines: 1,
                                                    style: TextStyle(
                                                      fontSize:
                                                          isNarrow ? 22 : 26,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: Colors.white,
                                                      letterSpacing: 2.5,
                                                      shadows: const [
                                                        Shadow(
                                                          color:
                                                              Color(0xFF00E5FF),
                                                          blurRadius: 14,
                                                        ),
                                                        Shadow(
                                                          color: Colors.black54,
                                                          offset: Offset(0, 2),
                                                          blurRadius: 4,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),

                                                SizedBox(
                                                    height: isShort ? 20 : 28),

                                                // Sound Toggle Row with 3D tactile switch
                                                Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        isNarrow ? 10 : 14,
                                                    vertical:
                                                        isNarrow ? 10 : 12,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withValues(
                                                            alpha: 0.06),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            20),
                                                    border: Border.all(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.12),
                                                      width: 1.2,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Flexible(
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Container(
                                                              padding:
                                                                  EdgeInsets.all(
                                                                      isNarrow
                                                                          ? 6
                                                                          : 7),
                                                              decoration:
                                                                  BoxDecoration(
                                                                shape: BoxShape
                                                                    .circle,
                                                                color: (isSoundOn
                                                                        ? const Color(
                                                                            0xFF00E5FF)
                                                                        : Colors
                                                                            .grey)
                                                                    .withValues(
                                                                        alpha:
                                                                            0.2),
                                                              ),
                                                              child: Icon(
                                                                isSoundOn
                                                                    ? Icons
                                                                        .volume_up_rounded
                                                                    : Icons
                                                                        .volume_off_rounded,
                                                                color: isSoundOn
                                                                    ? const Color(
                                                                        0xFF00E5FF)
                                                                    : Colors
                                                                        .white70,
                                                                size: isNarrow
                                                                    ? 19
                                                                    : 22,
                                                              ),
                                                            ),
                                                            SizedBox(
                                                                width: isNarrow
                                                                    ? 8
                                                                    : 10),
                                                            Flexible(
                                                              child: FittedBox(
                                                                fit: BoxFit
                                                                    .scaleDown,
                                                                alignment:
                                                                    Alignment
                                                                        .centerLeft,
                                                                child: Text(
                                                                  isUltraNarrow
                                                                      ? 'Sound'
                                                                      : 'Sound Effects',
                                                                  maxLines: 1,
                                                                  style:
                                                                      TextStyle(
                                                                    color: Colors
                                                                        .white,
                                                                    fontSize:
                                                                        isNarrow
                                                                            ? 13.5
                                                                            : 15,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    letterSpacing:
                                                                        0.2,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Transform.scale(
                                                        scale: isUltraNarrow
                                                            ? 0.84
                                                            : 1.0,
                                                        alignment: Alignment
                                                            .centerRight,
                                                        child:
                                                            _build3DToggleSwitch(
                                                          value: isSoundOn,
                                                          onChanged:
                                                              _toggleSound,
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
                                    ),
                                  ),
                                ),

                                const Spacer(flex: 2),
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

  // 3D Tactile Toggle Switch
  Widget _build3DToggleSwitch({
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return GestureDetector(
      onTap: () {
        onChanged(!value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeInOut,
        width: 58,
        height: 32,
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: value
                ? [
                    const Color(0xFF00E5FF).withValues(alpha: 0.35),
                    const Color(0xFF00B0FF).withValues(alpha: 0.45)
                  ]
                : [
                    Colors.black.withValues(alpha: 0.5),
                    Colors.black.withValues(alpha: 0.7)
                  ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          border: Border.all(
            color: value
                ? const Color(0xFF00E5FF).withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.25),
            width: 1.5,
          ),
          boxShadow: [
            if (value)
              BoxShadow(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
                blurRadius: 10,
                spreadRadius: 1,
              ),
          ],
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 25,
            height: 25,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: value
                    ? [const Color(0xFF00E5FF), const Color(0xFF0091EA)]
                    : [const Color(0xFFB0BEC5), const Color(0xFF78909C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                value ? Icons.check_rounded : Icons.close_rounded,
                color: value ? const Color(0xFF021B2D) : Colors.white70,
                size: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
