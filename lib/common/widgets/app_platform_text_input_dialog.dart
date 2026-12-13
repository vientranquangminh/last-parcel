import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../extensions/platform_ext.dart';

/// Asks the user for a short text; returns it trimmed, or null if cancelled.
Future<String?> showAppTextInputDialog(
  BuildContext context, {
  required String title,
  required String confirmText,
  required String cancelText,
  String initialText = '',
  String? hintText,
}) {
  Widget builder(BuildContext context) => _TextInputDialog(
    title: title,
    confirmText: confirmText,
    cancelText: cancelText,
    initialText: initialText,
    hintText: hintText,
  );
  return context.isCupertino
      ? showCupertinoDialog<String>(context: context, builder: builder)
      : showDialog<String>(context: context, builder: builder);
}

/// Alert dialog with one text field and cancel and confirm actions.
class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.confirmText,
    required this.cancelText,
    required this.initialText,
    this.hintText,
  });

  final String title;
  final String confirmText;
  final String cancelText;
  final String initialText;
  final String? hintText;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final _controller = TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Closes the dialog with the text, if there is any.
  void _submit() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final title = Text(widget.title);
    final cancel = Text(widget.cancelText);
    final confirm = Text(widget.confirmText);
    if (context.isCupertino) {
      return CupertinoAlertDialog(
        title: title,
        content: CupertinoTextField(
          controller: _controller,
          autofocus: true,
          placeholder: widget.hintText,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: cancel,
          ),
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, value, _) => CupertinoDialogAction(
              onPressed: value.text.trim().isEmpty ? null : _submit,
              child: confirm,
            ),
          ),
        ],
      );
    }
    return AlertDialog(
      title: title,
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(hintText: widget.hintText),
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: cancel),
        ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, value, _) => TextButton(
            onPressed: value.text.trim().isEmpty ? null : _submit,
            child: confirm,
          ),
        ),
      ],
    );
  }
}
