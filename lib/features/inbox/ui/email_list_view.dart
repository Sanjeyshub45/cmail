import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../shared/providers.dart';
import 'widgets/email_list_tile.dart';
import 'widgets/empty_state.dart';
import 'widgets/shimmer_tile.dart';

class EmailListView extends ConsumerWidget {
  const EmailListView({required this.category, super.key});

  final CategoryType category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final emails = ref.watch(emailsByCategoryProvider(category.id));

    return RefreshIndicator(
      onRefresh: () async =>
          ref.invalidate(emailsByCategoryProvider(category.id)),
      child: emails.when(
        loading: () => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _SlowLoadingFeedback(),
            for (var index = 0; index < 6; index++) const ShimmerEmailTile(),
          ],
        ),
        error: (error, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            EmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Could not load ${category.shortLabel}',
              message: '$error',
            ),
          ],
        ),
        data: (items) {
          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                EmptyState(
                  icon: category.icon,
                  title: 'No ${category.shortLabel.toLowerCase()} mail',
                  message: 'Pull to refresh or sync your Gmail account.',
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              return EmailListTile(email: items[index], category: category);
            },
          );
        },
      ),
    );
  }
}

class _SlowLoadingFeedback extends StatefulWidget {
  const _SlowLoadingFeedback();

  @override
  State<_SlowLoadingFeedback> createState() => _SlowLoadingFeedbackState();
}

class _SlowLoadingFeedbackState extends State<_SlowLoadingFeedback> {
  var _showMessage = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showMessage = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_showMessage) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        'Still connecting to Firestore...',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: const Color(0xFF5B6472),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
