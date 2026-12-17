import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../../../flavor_config.dart';
import '../model/delivery_reward.dart';

class RewardedVideo extends ChangeNotifier {
  RewardedVideo({
    Set<DeliveryReward> placements = const {
      DeliveryReward.doubleProfit,
      DeliveryReward.vipContract,
    },
  }) : _placements = Set.unmodifiable(placements);

  final Set<DeliveryReward> _placements;

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get enabled =>
      _supported && const bool.fromEnvironment('REWARDED_ADS');
  static const _trialHintUnit = String.fromEnvironment('ADMOB_TRIAL_HINT_UNIT');
  static const _careerUnit = String.fromEnvironment('ADMOB_CAREER_UNIT');
  static bool get trialHintEnabled =>
      _supported &&
      (FlavorConfig.isStaging || (enabled && _trialHintUnit.isNotEmpty));
  static const _bannerUnit = String.fromEnvironment('ADMOB_CAREER_BANNER_UNIT');
  static String? get careerBannerUnit {
    if (!_supported) return null;
    if (FlavorConfig.isStaging) return 'ca-app-pub-3940256099942544/6300978111';
    return enabled && _bannerUnit.isNotEmpty ? _bannerUnit : null;
  }

  bool get canRequestBanner =>
      _initialized && _allowed && careerBannerUnit != null;

  static const _testOnly =
      kDebugMode &&
      bool.fromEnvironment('REWARDED_TEST_MODE') &&
      String.fromEnvironment('ADMOB_ANDROID_APP_ID') == '';
  static const _testUnit = 'ca-app-pub-3940256099942544/5224354917';
  final _ready = <DeliveryReward, RewardedAd>{};
  final _loading = <DeliveryReward>{};
  final _retry = <DeliveryReward, Timer>{};
  bool _initialized = false;
  bool _allowed = false;
  bool _disposed = false;
  bool isShowing = false;
  bool privacyRequired = false;

  String _unit(DeliveryReward reward) => switch (reward) {
    DeliveryReward.doubleProfit => const String.fromEnvironment(
      'ADMOB_DOUBLE_PROFIT_UNIT',
      defaultValue: _testUnit,
    ),
    DeliveryReward.vipContract => const String.fromEnvironment(
      'ADMOB_VIP_UNIT',
      defaultValue: _testUnit,
    ),
    DeliveryReward.trialHint =>
      FlavorConfig.isStaging ? _testUnit : _trialHintUnit,
    DeliveryReward.careerBoost =>
      FlavorConfig.isStaging ? _testUnit : _careerUnit,
  };

  Future<void> start() async {
    final finished = Completer<void>();
    void finish() {
      if (!finished.isCompleted) finished.complete();
    }

    try {
      if (_testOnly) {
        await _configureRequests(allowed: true, requiresPrivacyOptions: false);
        return;
      }
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => ConsentForm.loadAndShowConsentFormIfRequired((_) => finish()),
        (_) => finish(),
      );
      await finished.future;
      if (!_disposed) await _applyConsent();
    } on Exception {
      return;
    }
  }

  Future<void> privacyOptions() async {
    if (isShowing) return;
    final finished = Completer<void>();
    try {
      await ConsentForm.showPrivacyOptionsForm((_) => finished.complete());
      await finished.future;
      if (!_disposed) await _applyConsent();
    } on Exception {
      return;
    }
  }

  Future<void> _applyConsent() async {
    final consent = ConsentInformation.instance;
    final requirement = await consent.getPrivacyOptionsRequirementStatus();
    final allowed = await consent.canRequestAds();
    await _configureRequests(
      allowed: allowed,
      requiresPrivacyOptions:
          requirement == PrivacyOptionsRequirementStatus.required,
    );
  }

  Future<void> _configureRequests({
    required bool allowed,
    required bool requiresPrivacyOptions,
  }) async {
    if (_disposed) return;
    privacyRequired = requiresPrivacyOptions;
    _allowed = allowed;
    if (!allowed) {
      for (final ad in _ready.values) {
        unawaited(ad.dispose());
      }
      _ready.clear();
    } else {
      if (!_initialized) await MobileAds.instance.initialize();
      if (_disposed) return;
      _initialized = true;
      for (final reward in _placements) {
        unawaited(_load(reward));
      }
    }
    notifyListeners();
  }

  Future<void> _load(DeliveryReward reward) async {
    if (_disposed ||
        !_allowed ||
        _ready.containsKey(reward) ||
        !_loading.add(reward)) {
      return;
    }
    try {
      await RewardedAd.load(
        adUnitId: _testOnly || _unit(reward).isEmpty
            ? _testUnit
            : _unit(reward),
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _loading.remove(reward);
            if (_disposed || !_allowed) {
              unawaited(ad.dispose());
              return;
            }
            _ready[reward] = ad;
            notifyListeners();
          },
          onAdFailedToLoad: (_) => _scheduleRetry(reward),
        ),
      );
    } on Exception {
      _scheduleRetry(reward);
    }
  }

  void _scheduleRetry(DeliveryReward reward) {
    _loading.remove(reward);
    if (_disposed || !_allowed) return;
    _retry[reward]?.cancel();
    _retry[reward] = Timer(
      const Duration(minutes: 1),
      () => unawaited(_load(reward)),
    );
  }

  bool canShow(DeliveryReward reward) =>
      _allowed && !isShowing && _ready.containsKey(reward);

  Future<void> show(DeliveryReward reward, VoidCallback earn) async {
    if (!canShow(reward) || _disposed) return;
    final ad = _ready.remove(reward)!;
    isShowing = true;
    notifyListeners();
    var earned = false;
    var completed = false;

    void finish() {
      if (completed) return;
      completed = true;
      unawaited(ad.dispose());
      isShowing = false;
      if (_disposed) return;
      notifyListeners();
      unawaited(_load(reward));
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, _) => finish(),
    );
    try {
      await ad.show(
        onUserEarnedReward: (_, _) {
          if (_disposed || earned || completed) return;
          earned = true;
          earn();
        },
      );
    } on Exception {
      finish();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _retry.values) {
      timer.cancel();
    }
    for (final ad in _ready.values) {
      unawaited(ad.dispose());
    }
    super.dispose();
  }
}
