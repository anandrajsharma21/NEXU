import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_language.dart';
import 'app_strings.dart';
import 'language_preference.dart';

class LanguagePicker extends ConsumerStatefulWidget {
  const LanguagePicker({super.key});

  @override
  ConsumerState<LanguagePicker> createState() => _LanguagePickerState();
}

class _LanguagePickerState extends ConsumerState<LanguagePicker> {
  bool _busy = false;

  Future<void> _choose(AppLanguage? selected) async {
    setState(() => _busy = true);
    final strings = AppStrings.of(context);
    try {
      final code = await showDialog<String>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: Text(strings.text(AppText.language)),
          children: [
            for (final option in [null, ...AppLanguage.values])
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.pop(dialogContext, option?.code ?? ''),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        option?.nativeName ??
                            strings.text(AppText.systemLanguage),
                      ),
                    ),
                    if (option == selected) const Icon(Icons.check),
                  ],
                ),
              ),
          ],
        ),
      );
      if (!mounted || code == null) return;
      await ref
          .read(languagePreferenceProvider.notifier)
          .select(AppLanguage.fromCode(code));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to save your language preference.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preference = ref.watch(languagePreferenceProvider);
    final selected = preference.asData?.value;
    final strings = AppStrings.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.language),
      title: Text(strings.text(AppText.language)),
      subtitle: Text(
        selected?.nativeName ?? strings.text(AppText.systemLanguage),
      ),
      onTap: _busy || preference.isLoading ? null : () => _choose(selected),
    );
  }
}
