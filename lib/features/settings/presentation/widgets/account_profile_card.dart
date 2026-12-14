import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme_context.dart';
import '../../../../core/widgets/app_widgets.dart';

import '../../../auth/presentation/providers/auth_session_provider.dart';

import '../../../workspace/presentation/providers/workspace_provider.dart';
import 'account_edit_dialog.dart';
import '../../domain/profile_export.dart';

class AccountProfileCard extends ConsumerWidget {
  const AccountProfileCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authUserProvider);

    return profile.when(
      loading: () {
        return const AppCard(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),

              child: CircularProgressIndicator(),
            ),
          ),
        );
      },

      error: (error, stackTrace) {
        return AppCard(
          child: Column(
            children: [
              const Text('Unable to load your profile.'),

              const SizedBox(height: 12),

              TextButton(
                onPressed: () {
                  ref.invalidate(authSessionProvider);
                },

                child: const Text('Retry'),
              ),
            ],
          ),
        );
      },

      data: (user) {
        if (user == null) {
          return const SizedBox.shrink();
        }

        final stored = ref.watch(userProfileProvider).asData?.value;
        final businessProfile = stored?.uid == user.uid ? stored : null;
        final name = businessProfile?.displayName ?? user.name;
        final successColor = context.isDark
            ? const Color(0xFF6EE7B7)
            : const Color(0xFF047857);

        final warningColor = context.isDark
            ? const Color(0xFFFCD34D)
            : const Color(0xFFB45309);

        return AppCard(
          padding: const EdgeInsets.all(20),

          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,

                    backgroundColor: context.primary,

                    foregroundColor: context.colors.onPrimary,

                    child: Text(
                      businessProfile?.initials ?? user.initials,

                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),

                  const SizedBox(width: 16),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Text(
                          name,

                          maxLines: 2,

                          overflow: TextOverflow.ellipsis,

                          style: context.typography.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          user.email ?? 'No email address',

                          maxLines: 2,

                          overflow: TextOverflow.ellipsis,

                          style: context.typography.bodySmall?.copyWith(
                            color: context.secondaryText,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Row(
                          children: [
                            Icon(
                              Icons.verified_user_outlined,

                              size: 16,

                              color: successColor,
                            ),

                            const SizedBox(width: 6),

                            Text(
                              'Signed in',

                              style: TextStyle(
                                color: successColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              const Divider(),

              const SizedBox(height: 8),

              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    Icons.email_outlined,

                    size: 20,

                    color: context.secondaryText,
                  ),

                  const Text('Email verification'),

                  Text(
                    user.emailVerified ? 'Verified' : 'Pending',

                    style: TextStyle(
                      color: user.emailVerified ? successColor : warningColor,

                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  if (businessProfile != null)
                    TextButton(
                      onPressed: () =>
                          _edit(context, user.uid, displayName: name),
                      child: const Text('Edit display name'),
                    ),
                  if (user.hasPasswordProvider)
                    TextButton(
                      onPressed: () => _edit(context, user.uid),
                      child: const Text('Change password'),
                    ),
                  if (businessProfile != null)
                    TextButton(
                      onPressed: () async {
                        final current = ref.read(currentUserProvider);
                        final profile = ref
                            .read(userProfileProvider)
                            .asData
                            ?.value;
                        if (current?.uid != user.uid ||
                            profile?.uid != user.uid) {
                          return;
                        }
                        try {
                          await FilePicker.saveFile(
                            fileName: 'NEXU-personal-profile.json',
                            mimeType: 'application/json',
                            bytes: exportPersonalProfile(current!, profile!),
                          );
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Could not save your profile.'),
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('Export my profile'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _edit(
    BuildContext context,
    String uid, {
    String? displayName,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AccountEditDialog(uid: uid, displayName: displayName),
    );
    if (saved == true && context.mounted) {
      AppSnackbar.success(
        context,
        displayName == null ? 'Password changed' : 'Name updated',
      );
    }
  }
}
