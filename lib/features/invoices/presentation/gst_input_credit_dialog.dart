import 'package:flutter/material.dart';

import '../../../core/widgets/app_widgets.dart';
import '../domain/gst_input_credit.dart';

class GstInputCreditDialog extends StatelessWidget {
  const GstInputCreditDialog({
    super.key,
    required this.statement,
    required this.summary,
    this.statementOnly = false,
  });

  final InputCreditStatement statement;
  final Map<InputCreditFollowUp, int> summary;
  final bool statementOnly;

  @override
  Widget build(BuildContext context) {
    final period = statement.period;
    final billCount = statement.bills.length;
    return AppFormDialog(
      title: statementOnly
          ? 'GSTR-2B statement review'
          : 'GSTR-2B purchase review',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${statement.gstin} · ${period.substring(0, 2)}/${period.substring(2)}',
          ),
          const SizedBox(height: 8),
          Text(
            'Reviewed $billCount ${billCount == 1 ? 'B2B bill' : 'B2B bills'}',
          ),
          if (statementOnly) ...[
            const SizedBox(height: 8),
            const Text(
              'This review uses the uploaded file. Purchase matching and eligibility checks are separate steps.',
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            'Verify the supplier invoice and eligibility before claiming credit.',
          ),
          const SizedBox(height: 16),
          for (final item in InputCreditFollowUp.values)
            if (summary[item] case final count?)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('${item.label} · $count'),
              ),
          if (statement.otherSections.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Review these sections separately: ${statement.otherSections.join(', ')}',
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Save review CSV'),
        ),
      ],
    );
  }
}
