import 'package:flutter/material.dart';

Future<bool> confirmLeave(
  BuildContext context, {
  required String title,
  required String message,
  String leaveLabel = 'Leave',
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(leaveLabel),
            ),
          ],
        ),
      ) ??
      false;
}
