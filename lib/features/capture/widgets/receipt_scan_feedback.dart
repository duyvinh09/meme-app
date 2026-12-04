import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../controllers/receipt_scan_controller.dart';
import '../models/receipt_scan_result.dart';

class ReceiptScanFeedback extends StatelessWidget {
  const ReceiptScanFeedback({
    required this.phase,
    required this.result,
    this.onRetry,
    this.requiresRestart = false,
    super.key,
  });

  final ReceiptScanPhase phase;
  final ReceiptScanResult? result;
  final VoidCallback? onRetry;
  final bool requiresRestart;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loading =
        phase == ReceiptScanPhase.loading || phase == ReceiptScanPhase.idle;
    final String? message = switch (phase) {
      ReceiptScanPhase.idle || ReceiptScanPhase.loading => l10n.receiptReading,
      ReceiptScanPhase.failed =>
        requiresRestart ? l10n.receiptRestartRequired : l10n.receiptFailed,
      ReceiptScanPhase.ready when result?.hasText == false =>
        l10n.receiptNoText,
      ReceiptScanPhase.ready
          when result?.amountVnd == null && result?.usdCents == null =>
        result?.foreignCurrency == true
            ? l10n.receiptForeignCurrency
            : l10n.receiptAmountUnknown,
      ReceiptScanPhase.ready => null,
    };

    final showRetry = !loading && onRetry != null;
    if (message == null && !showRetry) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (message != null)
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySecondary(context)
                  .copyWith(color: AppColors.darkTextSecondary),
            ),
          ),
        if (showRetry)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryBlue,
              minimumSize: const Size(44, 44),
            ),
            onPressed: onRetry,
            child: Text(l10n.receiptRetry),
          ),
      ]),
    );
  }
}
