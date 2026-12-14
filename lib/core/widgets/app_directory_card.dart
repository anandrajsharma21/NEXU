import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'app_card.dart';

class AppDirectoryCard extends StatelessWidget {
  const AppDirectoryCard({
    super.key,
    required this.name,
    required this.details,
    required this.onOpen,
    this.onEdit,
    this.onArchive,
    this.archiveLabel = 'Archive',
  });

  final String name;
  final List<String> details;
  final VoidCallback? onOpen;
  final VoidCallback? onEdit;
  final VoidCallback? onArchive;
  final String archiveLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(name),
          subtitle: details.isEmpty ? null : Text(details.join(' · ')),
          onTap: onOpen,
          trailing: onEdit == null && onArchive == null
              ? null
              : PopupMenuButton<VoidCallback>(
                  tooltip: 'Actions for $name',
                  onSelected: (action) => action(),
                  itemBuilder: (context) => [
                    if (onEdit case final edit?)
                      PopupMenuItem(value: edit, child: const Text('Edit')),
                    if (onArchive case final archive?)
                      PopupMenuItem(value: archive, child: Text(archiveLabel)),
                  ],
                ),
        ),
      ),
    );
  }
}
