import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_template/common/widgets/app_keyboard_shortcuts.dart';
import 'package:flutter_template/common/widgets/app_tap_target.dart';

import '../helpers/screen_util.dart';

/// Pumps [home] in an app with the app-wide keyboard shortcuts.
Future<void> _pumpApp(
  WidgetTester tester,
  Widget home, {
  VoidCallback? onSearch,
}) {
  return tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => screenUtilBuilder(
        context,
        AppKeyboardShortcuts(onSearch: onSearch, child: child!),
      ),
      home: home,
    ),
  );
}

/// A page with a button that pushes a second page holding a text field.
class _FirstPage extends StatelessWidget {
  const _FirstPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(
              body: Column(children: [Text('second'), TextField()]),
            ),
          ),
        ),
        child: const Text('open'),
      ),
    );
  }
}

void main() {
  testWidgets('Escape leaves a text field first, then goes back', (
    tester,
  ) async {
    await _pumpApp(tester, const _FirstPage());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>(),
      isNull,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
  });

  testWidgets('Escape closes a dialog without leaving the page', (
    tester,
  ) async {
    await _pumpApp(tester, const _FirstPage());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    showDialog<void>(
      context: tester.element(find.text('second')),
      builder: (_) => const AlertDialog(content: Text('dialog')),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('dialog'), findsNothing);
    expect(find.text('second'), findsOneWidget);
  });

  testWidgets('Ctrl+F focuses the page search, or falls back', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var fallbacks = 0;
    await _pumpApp(
      tester,
      Scaffold(
        body: AppSearchShortcut(
          focusNode: focus,
          child: Column(
            children: [
              TextField(focusNode: focus),
              TextButton(onPressed: () {}, child: const Text('item')),
            ],
          ),
        ),
      ),
      onSearch: () => fallbacks++,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focus.hasFocus, isFalse);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(focus.hasFocus, isTrue);
    expect(fallbacks, 0);
  });

  testWidgets('a tap target activates with Enter and shows focus', (
    tester,
  ) async {
    var taps = 0;
    var focused = false;
    await _pumpApp(
      tester,
      Scaffold(
        body: AppTapTarget(
          onTap: () => taps++,
          builder: (context, isFocused, hovered) {
            focused = isFocused;
            return const Text('word');
          },
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focused, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(taps, 2);
  });
}
