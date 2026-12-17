import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:word_puzzle/services/daily_service.dart';

/// Shared floating SnackBar shown after earning coins from a rewarded ad.
void showAdRewardSnackBar(BuildContext context, int rewardCoins) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E033A),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(
            color: Color(0xFFFFD700),
            width: 1.6,
          ),
        ),
        content: Row(
          children: [
            const Text('🪙', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '🎉 +$rewardCoins Arcade Coins Added!',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

class AdPlaybackPage extends StatefulWidget {
  final VoidCallback onAdComplete;
  final bool isRewardAd;
  final bool updateWatchAdTask;

  const AdPlaybackPage({
    super.key,
    required this.onAdComplete,
    this.isRewardAd = false,
    this.updateWatchAdTask = false,
  });

  @override
  State<AdPlaybackPage> createState() => _AdPlaybackPageState();
}

class _AdPlaybackPageState extends State<AdPlaybackPage> {
  RewardedInterstitialAd? _rewardedInterstitialAd;
  Timer? _timeoutTimer;
  bool _isAdLoaded = false;
  bool _isRewardEarned = false;
  bool _hasClosed = false;

  String get _adUnitId {
    if (kDebugMode) {
      // Official Google AdMob sample test ad unit ID for Rewarded Interstitial
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/5354046379'
          : 'ca-app-pub-3940256099942544/6978759866';
    }
    // Production real ad unit ID
    return 'ca-app-pub-3212732022684570/8803285020';
  }

  @override
  void initState() {
    super.initState();
    _loadAndShowAd();
  }

  void _finishAndClose({bool isError = false}) async {
    if (_hasClosed) return;
    _hasClosed = true;
    _timeoutTimer?.cancel();

    if (mounted) {
      Navigator.pop(context);
    }

    if (widget.isRewardAd) {
      if (_isRewardEarned) {
        if (widget.updateWatchAdTask) {
          await DailyService().updateTaskProgress(
            taskKey: 'watch_ad',
            increment: 1,
            gameName: 'Wordix',
          );
        }
        widget.onAdComplete();
      } else if (!isError) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Watch full ad to earn reward'),
          ),
        );
      }
    } else {
      // For level win / interstitial ads, always proceed to success screen
      widget.onAdComplete();
    }
  }

  void _loadAndShowAd() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.isRewardAd) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ads are not supported on this platform.'),
            ),
          );
        }
        _finishAndClose(isError: true);
      });
      return;
    }

    try {
      var connectivityResult = await (Connectivity().checkConnectivity());
      if (connectivityResult.contains(ConnectivityResult.none)) {
        if (mounted && widget.isRewardAd) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No internet connection. Try again.')),
          );
        }
        _finishAndClose(isError: true);
        return;
      }
    } catch (e) {
      print('Connectivity check failed: $e');
    }

    _timeoutTimer = Timer(const Duration(seconds: 15), () {
      if (!_isAdLoaded && !_hasClosed) {
        _finishAndClose(isError: true);
      }
    });

    RewardedInterstitialAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
        onAdLoaded: (RewardedInterstitialAd ad) {
          _timeoutTimer?.cancel();
          if (!mounted || _hasClosed) {
            ad.dispose();
            return;
          }
          _rewardedInterstitialAd = ad;
          setState(() {
            _isAdLoaded = true;
          });
          _showRewardedInterstitialAd();
        },
        onAdFailedToLoad: (LoadAdError error) {
          print('RewardedInterstitialAd failed to load: $error');
          _finishAndClose(isError: true);
        },
      ),
    );
  }

  void _showRewardedInterstitialAd() {
    if (_rewardedInterstitialAd == null) {
      _finishAndClose(isError: true);
      return;
    }

    _rewardedInterstitialAd!.fullScreenContentCallback =
        FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _finishAndClose();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        print('Ad failed to show: $error');
        ad.dispose();
        _finishAndClose(isError: true);
      },
    );

    _rewardedInterstitialAd!.show(
      onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
        print('Reward earned: ${reward.amount} ${reward.type}');
        _isRewardEarned = true;
      },
    );
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _rewardedInterstitialAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        return;
      },
      child: SafeArea(
        child: Scaffold(
          backgroundColor: Colors.black.withValues(alpha: 0.8),
          body: const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
        ),
      ),
    );
  }
}
