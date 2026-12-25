import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';
import 'ads_backend.dart';

/// AdMob via google_mobile_ads, with Google's consent form (UMP).
///
/// Full-screen ads are preloaded so they appear instantly at a break; a new
/// one is loaded after each is shown.
class GoogleAdsBackend implements AdsBackend {
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  AppOpenAd? _appOpen;
  DateTime? _appOpenLoadedAt;
  Completer<bool>? _appOpenLoading;
  final ValueNotifier<bool> _rewardedReady = ValueNotifier(false);
  bool _started = false;
  int _interstitialRetry = 0;
  int _rewardedRetry = 0;

  @override
  ValueListenable<bool> get rewardedReady => _rewardedReady;

  @override
  Future<bool> initialize() async {
    final consentDone = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) {
        if (!consentDone.isCompleted) consentDone.complete();
      }),
      (_) {
        if (!consentDone.isCompleted) consentDone.complete();
      },
    );
    await consentDone.future;
    // If the update failed (e.g. offline), consent from a previous session
    // still counts.
    if (!await ConsentInformation.instance.canRequestAds()) return false;
    if (!_started) {
      _started = true;
      await MobileAds.instance.initialize();
      _loadInterstitial();
      _loadRewarded();
    }
    return true;
  }

  /// Retries with a growing delay (30 s, 60 s, ... up to 10 min).
  Duration _backoff(int attempt) =>
      Duration(seconds: (30 * (1 << attempt.clamp(0, 4))).clamp(30, 600));

  void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialRetry = 0;
          _interstitial = ad;
        },
        onAdFailedToLoad: (error) {
          debugPrint('Interstitial failed to load: $error');
          Timer(_backoff(_interstitialRetry++), _loadInterstitial);
        },
      ),
    );
  }

  void _loadRewarded() {
    RewardedAd.load(
      adUnitId: AdConfig.rewardedId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedRetry = 0;
          _rewarded = ad;
          _rewardedReady.value = true;
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded failed to load: $error');
          Timer(_backoff(_rewardedRetry++), _loadRewarded);
        },
      ),
    );
  }

  @override
  Future<bool> showInterstitial() {
    final ad = _interstitial;
    if (ad == null) return Future.value(false);
    _interstitial = null;
    final closed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
        if (!closed.isCompleted) closed.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _loadInterstitial();
        if (!closed.isCompleted) closed.complete(false);
      },
    );
    ad.show();
    return closed.future;
  }

  /// App open ads expire after 4 hours (Google's guidance).
  bool get _appOpenFresh =>
      _appOpen != null &&
      DateTime.now().difference(_appOpenLoadedAt!) < const Duration(hours: 4);

  @override
  Future<bool> prepareAppOpen() {
    if (!_started) return Future.value(false);
    if (_appOpenFresh) return Future.value(true);
    _appOpen?.dispose();
    _appOpen = null;
    final pending = _appOpenLoading;
    if (pending != null) return pending.future;
    final loading = _appOpenLoading = Completer<bool>();
    AppOpenAd.load(
      adUnitId: AdConfig.appOpenId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpen = ad;
          _appOpenLoadedAt = DateTime.now();
          _appOpenLoading = null;
          loading.complete(true);
        },
        onAdFailedToLoad: (error) {
          debugPrint('App open ad failed to load: $error');
          _appOpenLoading = null;
          loading.complete(false);
        },
      ),
    );
    return loading.future;
  }

  @override
  Future<bool> showAppOpen() {
    final ad = _appOpen;
    if (ad == null || !_appOpenFresh) return Future.value(false);
    _appOpen = null;
    final closed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<AppOpenAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        prepareAppOpen(); // ready for the next open
        if (!closed.isCompleted) closed.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        prepareAppOpen();
        if (!closed.isCompleted) closed.complete(false);
      },
    );
    ad.show();
    return closed.future;
  }

  @override
  Future<bool> showRewarded() {
    final ad = _rewarded;
    if (ad == null) return Future.value(false);
    _rewarded = null;
    _rewardedReady.value = false;
    var earned = false;
    final closed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadRewarded();
        if (!closed.isCompleted) closed.complete(earned);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _loadRewarded();
        if (!closed.isCompleted) closed.complete(false);
      },
    );
    ad.show(onUserEarnedReward: (_, _) => earned = true);
    return closed.future;
  }

  @override
  Future<bool> privacyOptionsRequired() async =>
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
      PrivacyOptionsRequirementStatus.required;

  @override
  Future<void> showPrivacyOptions() {
    final done = Completer<void>();
    ConsentForm.showPrivacyOptionsForm((_) => done.complete());
    return done.future;
  }

  @override
  Widget buildBanner() => const _AdaptiveBanner();
}

/// Anchored adaptive banner for the current width. Reloads when the width
/// changes (rotation) and takes no space until an ad has loaded.
class _AdaptiveBanner extends StatefulWidget {
  const _AdaptiveBanner();

  @override
  State<_AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends State<_AdaptiveBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  int? _width;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width != _width) {
      _width = width;
      _load(width);
    }
  }

  Future<void> _load(int width) async {
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || size == null || width != _width) return;
    final old = _ad;
    final ad = BannerAd(
      adUnitId: AdConfig.bannerId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (mounted && identical(_ad, ad)) {
            setState(() {
              _ad = null;
              _loaded = false;
            });
          }
        },
      ),
    );
    setState(() {
      _ad = ad;
      _loaded = false;
    });
    await old?.dispose();
    await ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
