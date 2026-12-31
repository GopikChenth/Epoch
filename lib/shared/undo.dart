import 'package:flutter/material.dart';

void offerUndo(
  BuildContext context,
  String message,
  Future<void> Function() restore,
) {
  showUndo(ScaffoldMessenger.of(context), message, restore);
}

void showUndo(
  ScaffoldMessengerState messenger,
  String message,
  Future<void> Function() restore,
) {
  if (!messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            try {
              await restore();
            } catch (_) {
              if (messenger.mounted) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Could not undo that change. Check for conflicting entries.',
                    ),
                  ),
                );
              }
            }
          },
        ),
      ),
    );
}
