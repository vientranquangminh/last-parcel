import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../common/widgets/app_circular_progress_indicator.dart';
import '../../../../common/widgets/app_platform_app_bar.dart';
import '../../../../common/widgets/app_platform_confirm_dialog.dart';
import '../../../../common/widgets/app_platform_elevated_button.dart';
import '../../../../common/widgets/app_platform_icon_button.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../common/widgets/app_scaffold.dart';
import '../../../../gen/assets.gen.dart';
import '../../../../navigation/route_const.dart';
import '../../data/notifier/backup_account.dart';
import '../../data/notifier/cosmetics.dart';
import '../../data/repository/cosmetic_store.dart';
import '../widget/depot_plate.dart';

class CosmeticShopPage extends ConsumerStatefulWidget {
  const CosmeticShopPage({super.key});

  @override
  ConsumerState<CosmeticShopPage> createState() => _CosmeticShopPageState();
}

class _CosmeticShopPageState extends ConsumerState<CosmeticShopPage> {
  bool _busy = false;
  String? _status;

  Future<void> _run(Future<String?> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    final strings = context.localization;
    try {
      final status = await operation();
      if (mounted) setState(() => _status = status);
    } on PlatformException catch (error) {
      if (!mounted) return;
      final code = PurchasesErrorHelper.getErrorCode(error);
      setState(
        () => _status = switch (code) {
          PurchasesErrorCode.purchaseCancelledError => null,
          PurchasesErrorCode.paymentPendingError => strings.shopPending,
          _ => strings.shopUnavailable,
        },
      );
    } on Exception {
      if (mounted) setState(() => _status = strings.shopUnavailable);
    } finally {
      if (mounted) {
        ref.invalidate(cosmeticCatalogProvider);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _restore(String? uid) async {
    final strings = context.localization;
    final confirmed = await showAppConfirmDialog(
      context,
      message: strings.shopRestoreConfirm,
      confirmText: strings.shopRestore,
      cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      destructive: false,
    );
    if (!confirmed || !mounted) return;
    await _run(() async {
      final restored = await ref.read(cosmeticStoreProvider).restore(uid);
      return restored.isEmpty
          ? strings.shopNothingRestored
          : strings.shopRestored;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = AppTheme.deliveryTheme(Theme.of(context));
    final configured = CosmeticStore.key.isNotEmpty;
    final catalog = configured ? ref.watch(cosmeticCatalogProvider) : null;
    final account = configured ? ref.watch(backupUserProvider) : null;
    final uid = account?.asData?.value?.uid;
    final currentCatalog = catalog?.asData?.value;
    final items = account?.asData != null && currentCatalog?.uid == uid
        ? currentCatalog
        : null;
    final loading = catalog?.isLoading == true || account?.isLoading == true;
    final allowTransactions =
        configured && !_busy && !loading && account?.asData != null;

    return Theme(
      data: theme,
      child: AppPlatformScaffold(
        backgroundColor: theme.colorScheme.surfaceContainerHigh,
        constrainBody: true,
        appBar: AppPlatformAppBar(
          title: Text(strings.shopTitle),
          leading: AppPlatformIconButton(
            icon: Icons.arrow_back,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: _busy
                ? null
                : () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.goNamed(AppRouteName.delivery);
                    }
                  },
          ),
        ),
        body: PopScope(
          canPop: !_busy,
          child: SafeArea(
            top: false,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
              children: [
                if (configured && account?.asData != null && uid == null)
                  Text(strings.shopGuest, style: theme.textTheme.bodySmall),
                if (!configured ||
                    catalog?.hasError == true ||
                    account?.hasError == true)
                  Text(strings.shopOffline, style: theme.textTheme.bodyMedium),
                if (loading)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    child: Center(
                      child: AppCircularProgressIndicator(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                for (final cosmetic in Cosmetic.values) ...[
                  SizedBox(height: 12.h),
                  _ProductCard(
                    cosmetic: cosmetic,
                    owned: items?.owned.contains(cosmetic) ?? false,
                    price: items?.packages[cosmetic]?.storeProduct.priceString,
                    onBuy:
                        !allowTransactions || items?.packages[cosmetic] == null
                        ? null
                        : () => _run(() async {
                            final bought = await ref
                                .read(cosmeticStoreProvider)
                                .buy(uid, cosmetic, items!.packages[cosmetic]!);
                            return bought
                                ? strings.shopOwned
                                : strings.shopPending;
                          }),
                  ),
                ],
                SizedBox(height: 12.h),
                AppPlatformTextButton(
                  text: strings.shopRestore,
                  onPressed: allowTransactions ? () => _restore(uid) : null,
                ),
                if (configured && catalog?.hasError == true)
                  AppPlatformTextButton(
                    text: strings.deliveryRetry,
                    onPressed: _busy
                        ? null
                        : () => ref.invalidate(cosmeticCatalogProvider),
                  ),
                if (_status != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(_status!, textAlign: TextAlign.center),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.cosmetic,
    required this.owned,
    required this.price,
    required this.onBuy,
  });

  final Cosmetic cosmetic;
  final bool owned;
  final String? price;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final theme = Theme.of(context);
    final (title, detail) = switch (cosmetic) {
      Cosmetic.scooter => (strings.shopScooter, strings.shopScooterDescription),
      Cosmetic.depot => (strings.shopDepot, strings.shopDepotDescription),
      Cosmetic.adFree => (strings.shopAdFree, strings.shopAdFreeDetail),
      Cosmetic.carrot => (strings.shopCarrot, strings.shopCarrotDetail),
      Cosmetic.frog => (strings.shopFrog, strings.shopFrogDetail),
      Cosmetic.toaster => (strings.shopToaster, strings.shopToasterDetail),
    };
    return DepotPlate(
      face: theme.colorScheme.surfaceContainerLow,
      edge: theme.colorScheme.inverseSurface,
      padding: EdgeInsets.all(14.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switch (cosmetic) {
            Cosmetic.scooter => Assets.delivery.scooterSkin.image(
              height: 118.h,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
            Cosmetic.depot => Assets.delivery.supporterDepot.image(
              height: 118.h,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
            Cosmetic.adFree => Icon(
              Icons.hide_image_rounded,
              size: 42,
              color: theme.colorScheme.primary,
            ),
            Cosmetic.carrot => const Text('🥕', style: TextStyle(fontSize: 48)),
            Cosmetic.frog => const Text('🐸', style: TextStyle(fontSize: 48)),
            Cosmetic.toaster => const Text(
              '🍞',
              style: TextStyle(fontSize: 48),
            ),
          },
          SizedBox(height: 8.h),
          Text(title, style: theme.textTheme.titleMedium),
          Text(detail, style: theme.textTheme.bodySmall),
          if (cosmetic.look != null)
            Text(strings.trialLookStats, style: theme.textTheme.bodySmall),
          SizedBox(height: 12.h),
          AppPlatformElevatedButton(
            text: owned
                ? strings.shopOwned
                : price == null
                ? strings.shopUnavailable
                : strings.shopBuy(price!),
            onPressed: owned ? null : onBuy,
          ),
        ],
      ),
    );
  }
}
