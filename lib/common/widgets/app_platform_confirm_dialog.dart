import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../extensions/platform_ext.dart';

/// Asks the user to confirm an action; returns true if confirmed.
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String message,
  required String confirmText,
  required String cancelText,
  String? title,
  bool destructive = true,
}) async {
  final titleText = title == null ? null : Text(title);
  final content = Text(message);
  final confirmed = context.isCupertino
      ? await showCupertinoDialog<bool>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: titleText,
            content: content,
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(cancelText),
              ),
              CupertinoDialogAction(
                onPressed: () => Navigator.of(context).pop(true),
                isDestructiveAction: destructive,
                isDefaultAction: !destructive,
                child: Text(confirmText),
              ),
            ],
          ),
        )
      : await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: titleText,
            content: content,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(cancelText),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(confirmText),
              ),
            ],
          ),
        );
  return confirmed ?? false;
}
