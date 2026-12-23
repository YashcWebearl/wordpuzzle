import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../modal/leaderboard_entry.dart';
import '../services/leaderboard_service.dart';
import '../widget/bg_container.dart';
import '../widget/sound.dart';

class LeaderboardScreen extends StatefulWidget {
  final String initialGameKey;

  const LeaderboardScreen({
    super.key,
    this.initialGameKey = 'wordix',
  });

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late String _selectedGameKey;

  bool _isLoadingOverall = true;
  bool _isLoadingBest = true;
  List<LeaderboardEntry> _overallEntries = [];
  List<LeaderboardEntry> _bestEntries = [];
  static final Map<String, List<LeaderboardEntry>> _overallCache = {};
  static final Map<String, List<LeaderboardEntry>> _bestCache = {};
  String _myDisplayName = '';

  static const List<Map<String, dynamic>> _games = [
    {
      'key': 'wordix',
      'label': 'WORDIX',
      'icon': Icons.grid_on_rounded,
      'color': Color(0xFF00E5FF),
    },
    {
      'key': 'crossword',
      'label': 'CROSSWORD',
      'icon': Icons.extension_rounded,
      'color': Color(0xFF00E676),
    },
    {
      'key': 'scramble',
      'label': 'SCRAMBLE',
      'icon': Icons.shuffle_rounded,
      'color': Color(0xFFE040FB),
    },
    {
      'key': 'balloon_rescue',
      'label': 'BALLOON',
      'icon': Icons.air_rounded,
      'color': Color(0xFFFFB300),
    },
  ];

  @override
  void initState() {
    super.initState();
    _selectedGameKey = widget.initialGameKey;
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {});
      }
    });
    _loadMyDisplayName();
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadMyDisplayName() async {
    final prefs = await SharedPreferences.getInstance();
    final email = (prefs.getString('email') ?? '').trim();
    String name = '';
    if (email.contains('@')) {
      name = email.split('@').first.trim();
    } else if (email.isNotEmpty) {
      name = email;
    }
    if (mounted) {
      setState(() => _myDisplayName = name);
    }
  }

  Color get _activeColor {
    for (final g in _games) {
      if (g['key'] == _selectedGameKey) return g['color'] as Color;
    }
    return const Color(0xFF00E5FF);
  }

  Color get _myHighlightColor => _activeColor;

  Future<void> _loadData({bool forceRefresh = false}) async {
    final String requestedKey = _selectedGameKey;
    final bool hasCache =
        !forceRefresh && _overallCache.containsKey(requestedKey);

    if (hasCache) {
      setState(() {
        _overallEntries = _overallCache[requestedKey]!;
        _isLoadingOverall = false;
      });
    } else {
      setState(() {
        _isLoadingOverall = true;
        _overallEntries = [];
      });
    }

    // Only fetch Overall leaderboard while Best Score tab is commented out
    final overallResults = await LeaderboardService.instance
        .fetchOverallLeaderboard(gameKey: requestedKey);

    // Store in per-game cache regardless of active tab
    _overallCache[requestedKey] = overallResults;

    /*
    final results = await Future.wait([
      LeaderboardService.instance
          .fetchOverallLeaderboard(gameKey: requestedKey),
      LeaderboardService.instance
          .fetchBestLeaderboard(gameKey: requestedKey),
    ]);
    _overallCache[requestedKey] = results[0];
    _bestCache[requestedKey] = results[1];
    */

    // Ignore UI update if the user already switched to another game
    if (!mounted || _selectedGameKey != requestedKey) return;
    setState(() {
      _overallEntries = overallResults;
      _isLoadingOverall = false;
    });
  }

  LeaderboardEntry? _findMyEntry(List<LeaderboardEntry> entries) {
    if (_myDisplayName.isEmpty) return null;
    final target = _myDisplayName.toLowerCase();
    for (final e in entries) {
      if (e.displayName.trim().toLowerCase() == target) return e;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final accent = _activeColor;
    final isOverall = _tabController.index == 0;
    final activeEntries = isOverall ? _overallEntries : _bestEntries;
    final myEntry = _findMyEntry(activeEntries);

    return Scaffold(
      body: BackgroundContainer(
        child: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.center,
              radius: 1.2,
              colors: [
                const Color(0xFF0D1B2A).withValues(alpha: 0.88),
                const Color(0xFF040914).withValues(alpha: 0.96),
              ],
            ),
          ),
          child: SafeArea(
          child: Column(
            children: [
              // Floating Header Capsule (matches Reward Vault top bar)
              Container(
                margin: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A072E).withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: const Color(0xFF9C27B0).withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF9C27B0).withValues(alpha: 0.25),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Circular Back Button
                    GestureDetector(
                      onTap: () {
                        AudioHelper().playButtonSound();
                        HapticFeedback.lightImpact();
                        Navigator.pop(context);
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0D1B2A).withValues(alpha: 0.7),
                          border: Border.all(
                            color: const Color(0xFF7C4DFF),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Color(0xFF00E5FF),
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Left-aligned Gold Title (same style as REWARD VAULT)
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Color(0xFFFFD54F), Color(0xFFFF9800)],
                          ).createShader(bounds),
                          child: Text(
                            'LEADERBOARD',
                            maxLines: 1,
                            style: GoogleFonts.fredoka(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Refresh Button
                    GestureDetector(
                      onTap: () {
                        AudioHelper().playButtonSound();
                        HapticFeedback.lightImpact();
                        _loadData();
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0D1B2A).withValues(alpha: 0.7),
                          border: Border.all(
                            color: const Color(0xFFFFD54F),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.refresh_rounded,
                          color: Color(0xFFFFD54F),
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Game Selector Chips
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  scrollDirection: Axis.horizontal,
                  itemCount: _games.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final game = _games[index];
                    final isSelected = game['key'] == _selectedGameKey;
                    final color = game['color'] as Color;
                    final icon = game['icon'] as IconData;
                    return GestureDetector(
                      onTap: () {
                        if (_selectedGameKey == game['key']) return;
                        AudioHelper().playButtonSound();
                        HapticFeedback.selectionClick();
                        setState(() => _selectedGameKey = game['key'] as String);
                        _loadData();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? color.withValues(alpha: 0.22)
                              : const Color(0xFF130424),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: isSelected ? color : Colors.white24,
                            width: isSelected ? 1.8 : 1,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.35),
                                    blurRadius: 10,
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              icon,
                              size: 16,
                              color: isSelected ? color : Colors.white60,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              game['label'] as String,
                              style: GoogleFonts.fredoka(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isSelected ? color : Colors.white70,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // NOTE: OVERALL / BEST SCORE Tab Bar temporarily hidden (only Overall shown)
              /*
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF130424),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: accent.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: accent, width: 1.5),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white60,
                  tabs: [
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'OVERALL',
                          maxLines: 1,
                          style: GoogleFonts.fredoka(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'BEST SCORE',
                          maxLines: 1,
                          style: GoogleFonts.fredoka(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),
              */

              // Rank List (Overall only; Best Score tab temporarily commented out)
              Expanded(
                child: _buildList(_overallEntries, _isLoadingOverall, accent),
                /*
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildList(_overallEntries, _isLoadingOverall, accent),
                    _buildList(_bestEntries, _isLoadingBest, accent),
                  ],
                ),
                */
              ),

              // Sticky Bottom YOUR RANK Bar
              _buildStickyMyRankBar(myEntry, accent),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildList(
    List<LeaderboardEntry> entries,
    bool isLoading,
    Color accent,
  ) {
    if (isLoading) {
      return Center(child: CircularProgressIndicator(color: accent));
    }

    if (entries.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          children: [
            const SizedBox(height: 100),
            Icon(Icons.leaderboard_rounded,
                size: 56, color: Colors.white.withValues(alpha: 0.3)),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'No scores yet!\nBe the first to rank #1',
                textAlign: TextAlign.center,
                style: GoogleFonts.fredoka(
                  fontSize: 16,
                  color: Colors.white60,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          final bool isMe = _myDisplayName.isNotEmpty &&
              entry.displayName.trim().toLowerCase() ==
                  _myDisplayName.toLowerCase();

          final Color rankColor = entry.rank == 1
              ? const Color(0xFFFFD700)
              : entry.rank == 2
                  ? const Color(0xFFC0C0C0)
                  : entry.rank == 3
                      ? const Color(0xFFCD7F32)
                      : accent;

          final Color cardBg = isMe
              ? _myHighlightColor.withValues(alpha: 0.18)
              : const Color(0xFF130424);
          final Color cardBorder = isMe
              ? _myHighlightColor
              : Colors.white12;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: cardBorder,
                width: isMe ? 1.8 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: rankColor.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(color: rankColor, width: 1.5),
                  ),
                  child: Text(
                    '#${entry.rank}',
                    style: GoogleFonts.fredoka(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: rankColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.fredoka(
                      fontSize: 15,
                      fontWeight: isMe ? FontWeight.w700 : FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isMe ? _myHighlightColor : rankColor)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${entry.score} pts',
                    style: GoogleFonts.fredoka(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isMe ? _myHighlightColor : rankColor,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStickyMyRankBar(LeaderboardEntry? myEntry, Color accent) {
    final String displayName = myEntry?.displayName ??
        (_myDisplayName.isNotEmpty ? _myDisplayName : 'You');
    final String rankText = myEntry != null ? '#${myEntry.rank}' : '--';
    final String scoreText =
        myEntry != null ? '${myEntry.score} pts' : '0 pts';

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: _myHighlightColor.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _myHighlightColor, width: 1.8),
        boxShadow: [
          BoxShadow(
            color: _myHighlightColor.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _myHighlightColor.withValues(alpha: 0.24),
              shape: BoxShape.circle,
              border: Border.all(color: _myHighlightColor, width: 1.6),
            ),
            child: Text(
              rankText,
              style: GoogleFonts.fredoka(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.fredoka(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: _myHighlightColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'YOU',
                        style: GoogleFonts.fredoka(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Colors.black,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  myEntry != null ? 'Your current rank' : 'Play to get ranked',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.fredoka(
                    fontSize: 11,
                    color: Colors.white60,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            scoreText,
            style: GoogleFonts.fredoka(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _myHighlightColor,
            ),
          ),
        ],
      ),
    );
  }
}
