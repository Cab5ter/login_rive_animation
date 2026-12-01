import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

Future<bool> celebrateCompletion(
  BuildContext context, {
  required String title,
  required String message,
  String action = 'Continuar',
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        final colors = Theme.of(context).colorScheme;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reduceMotion)
                Icon(Icons.verified_rounded, color: colors.primary, size: 100)
              else
                Lottie.asset(
                  'assets/python-completion.json',
                  height: 144,
                  repeat: false,
                  errorBuilder: (_, _, _) => Icon(
                    Icons.verified_rounded,
                    color: colors.primary,
                    size: 100,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(action),
            ),
          ],
        );
      },
    ) ??
    false;
