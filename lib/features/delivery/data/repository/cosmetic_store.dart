import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

enum CourierLook { standard, carrot, frog, toaster }

enum Cosmetic {
  scooter('lp_vehicle_skin_pack', 'lp_vehicle_skins'),
  depot('lp_supporter_pack', 'lp_supporter'),
  adFree('lp_remove_ads', 'lp_ad_free'),
  carrot('lp_carrot_vehicle', 'lp_carrot_style', CourierLook.carrot),
  frog('lp_frog_vehicle', 'lp_frog_style', CourierLook.frog),
  toaster('lp_toaster_vehicle', 'lp_toaster_style', CourierLook.toaster);

  const Cosmetic(this.productId, this.entitlementId, [this.look]);
  final String productId;
  final String entitlementId;
  final CourierLook? look;
}

class CosmeticCatalog {
  const CosmeticCatalog(this.owned, this.packages, {this.uid});
  final String? uid;
  final Set<Cosmetic> owned;
  final Map<Cosmetic, Package> packages;
}

class CosmeticStore {
  CosmeticStore(this.apiKey, this.currentUid);
  final String apiKey;
  final String? Function() currentUid;
  Future<void> _queue = Future.value();
  bool _configured = false;

  static String get key {
    if (kIsWeb) return '';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => const String.fromEnvironment(
        'REVENUECAT_GOOGLE_KEY',
      ),
      TargetPlatform.iOS => const String.fromEnvironment(
        'REVENUECAT_APPLE_KEY',
      ),
      _ => '',
    };
  }

  Future<CosmeticCatalog> catalog(String? uid) => _withAccount(uid, () async {
    final info = await Purchases.getCustomerInfo();
    final packages = <Cosmetic, Package>{};
    try {
      final offering = (await Purchases.getOfferings()).current;
      for (final package in offering?.availablePackages ?? const <Package>[]) {
        for (final cosmetic in Cosmetic.values) {
          if (package.storeProduct.identifier == cosmetic.productId) {
            packages[cosmetic] = package;
          }
        }
      }
    } on Exception {
      return CosmeticCatalog(_owned(info), const {}, uid: uid);
    }
    return CosmeticCatalog(_owned(info), Map.unmodifiable(packages), uid: uid);
  });

  Future<bool> buy(String? uid, Cosmetic cosmetic, Package package) =>
      _withAccount(uid, () async {
        if (package.storeProduct.identifier != cosmetic.productId) {
          throw ArgumentError('Unexpected cosmetic product.');
        }
        final purchase = await Purchases.purchase(
          PurchaseParams.package(package),
        );
        return _owned(purchase.customerInfo).contains(cosmetic);
      });

  Future<Set<Cosmetic>> restore(String? uid) =>
      _withAccount(uid, () async => _owned(await Purchases.restorePurchases()));

  Set<Cosmetic> _owned(CustomerInfo info) => {
    for (final cosmetic in Cosmetic.values)
      if (info.entitlements.active.containsKey(cosmetic.entitlementId))
        cosmetic,
  };

  Future<T> _withAccount<T>(String? uid, Future<T> Function() operation) {
    final result = _queue.then((_) async {
      _checkAccount(uid);
      if (!_configured) {
        final configuration = PurchasesConfiguration(apiKey)..appUserID = uid;
        await Purchases.configure(configuration);
        _configured = true;
      }
      if (uid != null && await Purchases.appUserID != uid) {
        await Purchases.logIn(uid);
      } else if (uid == null && !await Purchases.isAnonymous) {
        await Purchases.logOut();
      }
      _checkAccount(uid);
      final value = await operation();
      _checkAccount(uid);
      return value;
    });
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  void _checkAccount(String? uid) {
    if (uid != currentUid()) {
      throw const FormatException('The active account changed.');
    }
  }
}
