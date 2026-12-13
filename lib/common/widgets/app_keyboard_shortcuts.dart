import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Asks the page in view to move keyboard focus to its search field.
class AppSearchIntent extends Intent {
  const AppSearchIntent();
}

/// App-wide keys: Escape leaves a text field or goes back a page, and Ctrl+F (Cmd+F) searches.
class AppKeyboardShortcuts extends StatelessWidget {
  const AppKeyboardShortcuts({super.key, this.onSearch, required this.child});

  /// Called on Ctrl+F when the focused page has no search field of its own.
  final VoidCallback? onSearch;
  final Widget child;

  /// Handles Escape and Ctrl+F before the app's default shortcuts see them.
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final focused = primaryFocus?.context;
    if (focused == null) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && !keyboard.isShiftPressed) {
      return _back(focused);
    }
    if (key == LogicalKeyboardKey.keyF &&
        (keyboard.isControlPressed || keyboard.isMetaPressed) &&
        !keyboard.isAltPressed) {
      _search(focused);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Leaves the focused text field, or pops the page; dialogs, sheets and menus close themselves.
  KeyEventResult _back(BuildContext focused) {
    final editable = focused.findAncestorStateOfType<EditableTextState>();
    const dismiss = DismissIntent();
    final dismissAction = Actions.maybeFind<DismissIntent>(
      editable?.context ?? focused,
      intent: dismiss,
    );
    if (dismissAction != null && dismissAction.isEnabled(dismiss)) {
      return KeyEventResult.ignored;
    }
    if (editable != null) {
      primaryFocus?.unfocus();
      return KeyEventResult.handled;
    }
    final navigator = Navigator.maybeOf(focused);
    if (navigator == null || !navigator.canPop()) {
      return KeyEventResult.ignored;
    }
    navigator.maybePop();
    return KeyEventResult.handled;
  }

  /// Focuses the page's search field, or falls back to [onSearch].
  void _search(BuildContext focused) {
    const intent = AppSearchIntent();
    final action = Actions.maybeFind<AppSearchIntent>(focused, intent: intent);
    if (action != null && action.isEnabled(intent)) {
      Actions.of(focused).invokeAction(action, intent, focused);
      return;
    }
    onSearch?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKeyEvent,
      child: child,
    );
  }
}

/// Lets Ctrl+F focus [focusNode] while focus is inside [child].
class AppSearchShortcut extends StatelessWidget {
  const AppSearchShortcut({
    super.key,
    required this.focusNode,
    required this.child,
  });

  final FocusNode focusNode;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: {
        AppSearchIntent: CallbackAction<AppSearchIntent>(
          onInvoke: (_) {
            focusNode.requestFocus();
            return null;
          },
        ),
      },
      child: child,
    );
  }
}
