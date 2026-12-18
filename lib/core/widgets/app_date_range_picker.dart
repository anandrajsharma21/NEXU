import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'app_dialog.dart';

Future<DateTimeRange?> showAppDateRangePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  required DateTimeRange initialDateRange,
  String? helpText,
}) {
  final form = GlobalKey<FormState>();
  var start = initialDateRange.start;
  var end = initialDateRange.end;
  var invalidOrder = false;
  return showDialog<DateTimeRange>(
    context: context,
    builder: (dialogContext) {
      final size = MediaQuery.sizeOf(dialogContext);
      if (size.width >= AppSpacing.tabletBreakpoint &&
          size.height >= 480 &&
          MediaQuery.textScalerOf(dialogContext).scale(16) <= 20) {
        return DateRangePickerDialog(
          firstDate: firstDate,
          lastDate: lastDate,
          initialDateRange: initialDateRange,
          helpText: helpText,
        );
      }
      return StatefulBuilder(
        builder: (context, setState) => AppFormDialog(
          title: helpText ?? 'Select date range',
          content: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InputDatePickerFormField(
                  firstDate: firstDate,
                  lastDate: lastDate,
                  initialDate: start,
                  fieldLabelText: 'Start date',
                  onDateSaved: (value) => start = value,
                ),
                const SizedBox(height: AppSpacing.lg),
                InputDatePickerFormField(
                  firstDate: firstDate,
                  lastDate: lastDate,
                  initialDate: end,
                  fieldLabelText: 'End date',
                  onDateSaved: (value) => end = value,
                ),
                if (invalidOrder) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'End date must be on or after the start date.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                form.currentState!.save();
                if (start.isAfter(end)) {
                  setState(() => invalidOrder = true);
                  return;
                }
                Navigator.of(dialogContext)
                    .pop(DateTimeRange(start: start, end: end));
              },
              child: const Text('Apply dates'),
            ),
          ],
        ),
      );
    },
  );
}
