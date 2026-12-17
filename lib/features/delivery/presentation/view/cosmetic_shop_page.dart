import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/resources/app_theme.dart';
import '../../../../gen/assets.gen.dart';
import '../../../../navigation/route_const.dart';
import '../../data/notifier/backup_account.dart';
import '../../data/notifier/cosmetics.dart';
import '../../data/repository/cosmetic_store.dart';
import '../widget/career_motion.dart';
import '../widget/trials_dialog.dart';
import '../widget/trials_result_dialog.dart';

enum _ShopSection { looks, extras }

class CosmeticShopPage extends ConsumerStatefulWidget {
  const CosmeticShopPage({super.key});

  @override
  ConsumerState<CosmeticShopPage> createState() => _CosmeticShopPageState();
}

class _CosmeticShopPageState extends ConsumerState<CosmeticShopPage> {
  _ShopSection _section = _ShopSection.looks;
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
    final confirmed = await showTrialsDialog<bool>(
      context,
      (context) => TrialsDialog(
        title: strings.shopRestore,
        icon: Icons.restore_rounded,
        footer: Row(
          children: [
            Expanded(
              child: ChunkyButton(
                label: MaterialLocalizations.of(context).cancelButtonLabel,
                icon: Icons.close_rounded,
                face: TrialsColors.mint,
                edge: TrialsColors.tealDeep,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChunkyButton(
                label: strings.shopRestore,
                icon: Icons.restore_rounded,
                face: TrialsColors.gold,
                edge: TrialsColors.goldDeep,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(strings.shopRestoreConfirm),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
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

    final products = [
      for (final product in Cosmetic.values)
        if ((product.look != null) == (_section == _ShopSection.looks)) product,
    ];
    final notice =
        _status ??
        switch ((configured, catalog?.hasError, account?.hasError, uid)) {
          (false, _, _, _) ||
          (_, true, _, _) ||
          (_, _, true, _) => strings.shopOffline,
          (true, _, _, null) when account?.asData != null => strings.shopGuest,
          _ => null,
        };

    final immediateNotice =
        loading || _status != null || (configured && catalog?.hasError == true);

    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: TrialsColors.ink,
        body: PopScope(
          canPop: !_busy,
          child: SafeArea(
            minimum: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final artHeight = (constraints.maxHeight - 292).clamp(
                      66.0,
                      146.0,
                    );
                    final columns = constraints.maxWidth >= 650
                        ? 3
                        : constraints.maxWidth >= 420
                        ? 2
                        : 1;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ShopHeader(
                          onBack: _busy
                              ? null
                              : () => context.canPop()
                                    ? context.pop()
                                    : context.goNamed(AppRouteName.trials),
                          onRestore: allowTransactions
                              ? () => _restore(uid)
                              : null,
                        ),
                        const SizedBox(height: 7),
                        _ShopTabs(
                          selected: _section,
                          inlineDescription:
                              _section == _ShopSection.looks && columns == 3,
                          onChanged: (section) =>
                              setState(() => _section = section),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: ListView(
                            key: ValueKey('shop-shelf-${_section.name}'),
                            padding: const EdgeInsets.only(bottom: 4),
                            children: [
                              if (immediateNotice)
                                _ShopNotice(
                                  message: notice,
                                  loading: loading,
                                  onRetry:
                                      configured &&
                                          catalog?.hasError == true &&
                                          !_busy
                                      ? () => ref.invalidate(
                                          cosmeticCatalogProvider,
                                        )
                                      : null,
                                ),
                              if (_section == _ShopSection.looks &&
                                  columns != 3)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    2,
                                    1,
                                    2,
                                    7,
                                  ),
                                  child: Text(
                                    strings.trialLookStats,
                                    style: const TextStyle(
                                      color: TrialsColors.mint,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              for (
                                var start = 0;
                                start < products.length;
                                start += columns
                              )
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (
                                          var slot = 0;
                                          slot < columns;
                                          slot++
                                        ) ...[
                                          if (slot > 0)
                                            const SizedBox(width: 10),
                                          Expanded(
                                            child:
                                                start + slot >= products.length
                                                ? const SizedBox.shrink()
                                                : _product(
                                                    products[start + slot],
                                                    items,
                                                    uid,
                                                    allowTransactions,
                                                    artHeight,
                                                  ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              if (!immediateNotice && notice != null)
                                _ShopNotice(
                                  message: notice,
                                  loading: false,
                                  onRetry: null,
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _product(
    Cosmetic product,
    CosmeticCatalog? catalog,
    String? uid,
    bool allowTransactions,
    double artHeight,
  ) {
    final package = catalog?.packages[product];
    final strings = context.localization;
    return _ProductCard(
      key: ValueKey('shop-product-${product.name}'),
      cosmetic: product,
      artHeight: artHeight,
      owned: catalog?.owned.contains(product) ?? false,
      price: package?.storeProduct.priceString,
      onBuy: !allowTransactions || package == null
          ? null
          : () => _run(() async {
              final bought = await ref
                  .read(cosmeticStoreProvider)
                  .buy(uid, product, package);
              return bought ? strings.shopOwned : strings.shopPending;
            }),
    );
  }
}

class _ShopHeader extends StatelessWidget {
  const _ShopHeader({required this.onBack, required this.onRestore});

  final VoidCallback? onBack;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) => Raised(
    face: TrialsColors.hud,
    edge: TrialsColors.ink,
    radius: 16,
    depth: 5,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    child: Row(
      children: [
        IconButton(
          key: const ValueKey('shop-back'),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          color: TrialsColors.cream,
          onPressed: onBack,
          icon: const BackButtonIcon(),
        ),
        const SizedBox(width: 6),
        const Icon(
          Icons.storefront_rounded,
          size: 23,
          color: TrialsColors.gold,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            context.localization.shopTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: TrialsColors.creamLight,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Flexible(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const ValueKey('shop-restore'),
              onPressed: onRestore,
              style: TextButton.styleFrom(
                foregroundColor: TrialsColors.mint,
                disabledForegroundColor: TrialsColors.mint.withValues(
                  alpha: .68,
                ),
                minimumSize: const Size(0, 44),
              ),
              icon: const Icon(Icons.restore_rounded, size: 18),
              label: Text(
                context.localization.shopRestore,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ShopTabs extends StatelessWidget {
  const _ShopTabs({
    required this.selected,
    required this.inlineDescription,
    required this.onChanged,
  });

  final _ShopSection selected;
  final bool inlineDescription;
  final ValueChanged<_ShopSection> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    return Row(
      children: [
        Flexible(
          child: SizedBox(
            width: 320,
            child: Row(
              children: [
                for (final section in _ShopSection.values) ...[
                  if (section != _ShopSection.looks) const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      selected: section == selected,
                      child: ChunkyTile(
                        key: ValueKey('shop-section-${section.name}'),
                        face: section == selected
                            ? TrialsColors.gold
                            : TrialsColors.mintLight,
                        edge: section == selected
                            ? TrialsColors.goldDeep
                            : TrialsColors.tealDeep,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        onPressed: () => onChanged(section),
                        child: Text(
                          section == _ShopSection.looks
                              ? strings.trialCourierLooks
                              : strings.shopExtras,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (inlineDescription) ...[
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              strings.trialLookStats,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: TrialsColors.mint,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ShopNotice extends StatelessWidget {
  const _ShopNotice({
    required this.message,
    required this.loading,
    required this.onRetry,
  });

  final String? message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: TrialsColors.hud,
          border: Border.all(color: TrialsColors.hudBorder),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Row(
            children: [
              if (loading)
                const SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: TrialsColors.gold,
                  ),
                )
              else
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: TrialsColors.mint,
                ),
              if (message != null)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 7),
                    child: Text(
                      message!,
                      style: const TextStyle(
                        color: TrialsColors.mint,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              if (onRetry != null)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: TrialsColors.cream,
                  ),
                  onPressed: onRetry,
                  child: Text(context.localization.deliveryRetry),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    super.key,
    required this.cosmetic,
    required this.artHeight,
    required this.owned,
    required this.price,
    required this.onBuy,
  });

  final Cosmetic cosmetic;
  final double artHeight;
  final bool owned;
  final String? price;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final (title, detail, art) = switch (cosmetic) {
      Cosmetic.scooter => (
        strings.shopScooter,
        strings.shopScooterDescription,
        Assets.delivery.scooterSkin,
      ),
      Cosmetic.depot => (
        strings.shopDepot,
        strings.shopDepotDescription,
        Assets.delivery.supporterDepot,
      ),
      Cosmetic.adFree => (strings.shopAdFree, strings.shopAdFreeDetail, null),
      Cosmetic.carrot => (
        strings.shopCarrot,
        strings.shopCarrotDetail,
        Assets.delivery.shopCarrot,
      ),
      Cosmetic.frog => (
        strings.shopFrog,
        strings.shopFrogDetail,
        Assets.delivery.shopFrog,
      ),
      Cosmetic.toaster => (
        strings.shopToaster,
        strings.shopToasterDetail,
        Assets.delivery.shopToaster,
      ),
    };

    return Raised(
      face: TrialsColors.creamLight,
      edge: TrialsColors.slabEdge,
      radius: 16,
      depth: 6,
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(
              height: artHeight,
              child: ColoredBox(
                color: TrialsColors.mint,
                child:
                    art?.image(
                      fit: cosmetic.look == null
                          ? BoxFit.contain
                          : BoxFit.cover,
                      excludeFromSemantics: true,
                    ) ??
                    const Icon(
                      Icons.hide_image_rounded,
                      size: 45,
                      color: TrialsColors.tealDeep,
                    ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            title,
            style: const TextStyle(
              color: TrialsColors.ink,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Text(
              detail,
              style: const TextStyle(
                color: TrialsColors.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ChunkyButton(
            key: ValueKey('shop-buy-${cosmetic.name}'),
            label: owned
                ? strings.shopOwned
                : price == null
                ? strings.shopUnavailable
                : strings.shopBuy(price!),
            icon: owned ? Icons.check_rounded : Icons.shopping_bag_outlined,
            face: TrialsColors.gold,
            edge: TrialsColors.goldDeep,
            onPressed: owned ? null : onBuy,
          ),
        ],
      ),
    );
  }
}
