import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants.dart';
import '../../../shared/providers.dart';
import 'email_list_view.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: CategoryType.values.length,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(classificationStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                LucideIcons.mail,
                color: Theme.of(context).colorScheme.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Text('Cmail'),
          ],
        ),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(LucideIcons.search, size: 22),
            onPressed: () => context.push('/search'),
          ),
          IconButton(
            tooltip: 'Sync',
            icon: const Icon(LucideIcons.refreshCw, size: 22),
            onPressed: _syncEmails,
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(LucideIcons.settings, size: 22),
            onPressed: () => context.push('/settings'),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(24),
              ),
              padding: const EdgeInsets.all(4),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelPadding: const EdgeInsets.symmetric(horizontal: 20),
                labelColor: const Color(0xFF111827),
                unselectedLabelColor: const Color(0xFF6B7280),
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                tabs: [
                  for (final category in CategoryType.values)
                    Tab(
                      height: 40,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(category.icon, color: category.color, size: 16),
                          const SizedBox(width: 8),
                          Text(category.shortLabel),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (status == ClassificationStatus.fetching ||
              status == ClassificationStatus.classifying)
            const LinearProgressIndicator(minHeight: 3),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                for (final category in CategoryType.values)
                  EmailListView(category: category),
              ],
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary),
              child: const Text('Cmail', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            ),
            ListTile(
              leading: const Icon(LucideIcons.inbox),
              title: const Text('Inbox'),
              onTap: () => context.pop(), // Closes drawer
            ),
            ListTile(
              leading: const Icon(LucideIcons.send),
              title: const Text('Sent'),
              onTap: () {
                context.pop();
                context.push('/folder/sent');
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.trash2),
              title: const Text('Trash'),
              onTap: () {
                context.pop();
                context.push('/folder/trash');
              },
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/compose'),
        icon: const Icon(LucideIcons.penTool),
        label: const Text('Compose'),
      ),
    );
  }

  Future<void> _syncEmails() async {
    final notifier = ref.read(classificationStatusProvider.notifier);
    notifier.set(ClassificationStatus.fetching);

    try {
      final emails = await ref
          .read(gmailRepositoryProvider)
          .fetchEmailMetadata();
      notifier.set(ClassificationStatus.classifying);
      await ref.read(llmRepositoryProvider).classifyEmails(emails);
      notifier.set(ClassificationStatus.done);
    } catch (error) {
      notifier.set(ClassificationStatus.error);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Sync failed: $error')));
    }
  }
}
