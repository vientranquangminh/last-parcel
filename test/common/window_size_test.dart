import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_template/common/resources/app_config.dart';
import 'package:flutter_template/common/resources/app_params.dart';
import 'package:flutter_template/common/resources/app_screen_util.dart';
import 'package:flutter_template/common/resources/window_size.dart';

void main() {
  test('window width classes follow the Material 3 breakpoints', () {
    expect(WindowSizeClass.fromWidth(412), WindowSizeClass.compact);
    expect(WindowSizeClass.fromWidth(599), WindowSizeClass.compact);
    expect(WindowSizeClass.fromWidth(600), WindowSizeClass.medium);
    expect(WindowSizeClass.fromWidth(839), WindowSizeClass.medium);
    expect(WindowSizeClass.fromWidth(840), WindowSizeClass.expanded);
  });

  test(
    'large screens are tablets and unfolded foldables in any orientation',
    () {
      expect(const Size(412, 915).isLargeScreen, isFalse);
      expect(const Size(915, 412).isLargeScreen, isFalse);
      expect(const Size(700, 840).isLargeScreen, isTrue);
      expect(const Size(1280, 800).isLargeScreen, isTrue);
    },
  );

  group('design size', () {
    test('phones keep the 375x812 design', () {
      for (final size in const [
        Size(375, 812),
        Size(412, 915),
        Size(430, 932),
      ]) {
        expect(AppScreenUtil.designSizeFor(size), AppConfiguration.mainAppSize);
      }
    });

    test('phones in landscape use the turned design', () {
      expect(
        AppScreenUtil.designSizeFor(const Size(915, 412)),
        AppConfiguration.mainAppSize.flipped,
      );
    });

    test('large screens scale by at most the cap', () {
      for (final size in const [
        Size(800, 1280),
        Size(1280, 800),
        Size(700, 840),
        Size(1366, 1024),
      ]) {
        final design = AppScreenUtil.designSizeFor(size);
        expect(
          size.width / design.width,
          lessThanOrEqualTo(AppParams.largeScreenMaxScale + 1e-9),
        );
        expect(
          size.height / design.height,
          lessThanOrEqualTo(AppParams.largeScreenMaxScale + 1e-9),
        );
      }
    });
  });

  test('the rail shows on landscape tablets and expanded windows', () {
    expect(const Size(390, 844).usesRail, isFalse);
    expect(const Size(820, 1180).usesRail, isFalse);
    expect(const Size(1180, 820).usesRail, isTrue);
    expect(const Size(900, 1200).usesRail, isTrue);
  });

  test('the content column is centred and never negative', () {
    expect(AppLayout.columnInset(390), 0);
    expect(AppLayout.columnInset(1000), 200);
    expect(AppLayout.columnInset(1000, maxWidth: 800), 100);
  });
}
