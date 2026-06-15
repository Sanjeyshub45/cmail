import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants.dart';
import '../../../shared/providers.dart';
import 'widgets/email_list_tile.dart';
import 'widgets/empty_state.dart';
import 'widgets/shimmer_tile.dart';

class FolderScreen extends ConsumerWidget {
  const FolderScreen({required this.folderId, super.key});

  final String folderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = folderId == 'sent' ? 'Sent' : 'Trash';
    final emptyIcon = folderId == 'sent' ? LucideIcons.send : LucideIcons.trash2;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ref.watch(folderEmailsProvider(folderId)).when(
            loading: () => ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 6,
              itemBuilder: (_, __) => const ShimmerEmailTile(),
            ),
            error: (error, _) => Center(child: Text('Error: $error')),
            data: (emails) {
              if (emails.isEmpty) {
                return EmptyState(
                  icon: emptyIcon,
                  title: 'Nothing in $title',
                  message: 'Emails you ${folderId == 'sent' ? 'send' : 'delete'} will appear here.',
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.refresh(folderEmailsProvider(folderId).future),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: emails.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    return EmailListTile(
                      email: emails[index],
                      category: CategoryType.realPerson,
                    );
                  },
                ),
              );
            },
          ),
    );
  }
}
