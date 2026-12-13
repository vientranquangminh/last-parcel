import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_circular_progress_indicator.dart';
import '../../../../common/widgets/app_platform_confirm_dialog.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../gen/assets.gen.dart';
import '../../data/notifier/backup_account.dart';
import '../../data/notifier/cosmetics.dart';
import '../../data/repository/cosmetic_store.dart';

class CosmeticShop extends ConsumerStatefulWidget {
  const CosmeticShop({super.key});

  @override
  ConsumerState<CosmeticShop> createState() => _CosmeticShopState();
}

class _CosmeticShopState extends ConsumerState<CosmeticShop> {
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

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final catalog = ref.watch(cosmeticCatalogProvider);
    final user = ref.watch(backupUserProvider);
    final uid = user.asData?.value?.uid;
    return SingleChildScrollView(
      padding: EdgeInsets.all(20.r),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.shopTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (uid == null) Text(strings.shopGuest),
          if (catalog.isLoading)
            AppCircularProgressIndicator(
              color: Theme.of(context).colorScheme.primary,
            ),
          if (catalog.hasError) Text(strings.shopUnavailable),
          if (catalog.asData?.value case final items?
              when user.hasValue && items.uid == uid)
            for (final cosmetic in Cosmetic.values)
              Row(
                children: [
                  SizedBox.square(
                    dimension: 54.r,
                    child:
                        (cosmetic == Cosmetic.scooter
                                ? Assets.delivery.scooterSkin
                                : Assets.delivery.supporterDepot)
                            .image(),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      cosmetic == Cosmetic.scooter
                          ? strings.shopScooter
                          : strings.shopDepot,
                    ),
                  ),
                  if (items.owned.contains(cosmetic))
                    Text(strings.shopOwned)
                  else if (items.packages[cosmetic] case final package?)
                    AppPlatformTextButton(
                      text: package.storeProduct.priceString,
                      onPressed: _busy || !user.hasValue
                          ? null
                          : () => _run(() async {
                              final bought = await ref
                                  .read(cosmeticStoreProvider)
                                  .buy(uid, cosmetic, package);
                              return bought
                                  ? strings.shopOwned
                                  : strings.shopPending;
                            }),
                    )
                  else
                    Text(strings.shopUnavailable),
                ],
              ),
          AppPlatformTextButton(
            text: strings.shopRestore,
            onPressed: _busy || !user.hasValue
                ? null
                : () async {
                    final confirmed = await showAppConfirmDialog(
                      context,
                      message: strings.shopRestoreConfirm,
                      confirmText: strings.shopRestore,
                      cancelText: MaterialLocalizations.of(context)
                          .cancelButtonLabel,
                      destructive: false,
                    );
                    if (!confirmed || !mounted) return;
                    await _run(() async {
                      final restored = await ref
                          .read(cosmeticStoreProvider)
                          .restore(uid);
                      return restored.isEmpty
                          ? strings.shopNothingRestored
                          : strings.shopRestored;
                    });
                  },
          ),
          if (_status != null) Text(_status!),
        ],
      ),
    );
  }
}
