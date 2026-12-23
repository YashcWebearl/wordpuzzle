class LeaderboardEntry {
  final int rank;
  final String displayName;
  final int score;

  const LeaderboardEntry({
    required this.rank,
    required this.displayName,
    required this.score,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json, {int fallbackRank = 0}) {
    final rawScore = json['cumulativeScore'] ?? json['bestScore'] ?? json['score'] ?? 0;
    return LeaderboardEntry(
      rank: (json['rank'] as num?)?.toInt() ?? fallbackRank,
      displayName: (json['displayName'] ?? json['name'] ?? 'Player').toString(),
      score: (rawScore as num?)?.toInt() ?? 0,
    );
  }
}

