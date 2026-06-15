import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants.dart';
import '../../../shared/providers.dart';
import 'widgets/email_list_tile.dart';
import 'widgets/empty_state.dart';
import 'widgets/shimmer_tile.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted && _query != value) {
        setState(() => _query = value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          onChanged: _onSearchChanged,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search in emails',
            border: InputBorder.none,
          ),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        actions: [
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear_rounded),
              onPressed: () {
                _searchController.clear();
                _onSearchChanged('');
              },
            ),
        ],
      ),
      body: _query.trim().isEmpty
          ? const EmptyState(
              icon: LucideIcons.search,
              title: 'Search Emails',
              message: 'Type a keyword to search your entire inbox.',
            )
          : ref.watch(searchEmailsProvider(_query)).when(
                loading: () => ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: 6,
                  itemBuilder: (_, __) => const ShimmerEmailTile(),
                ),
                error: (error, _) => Center(child: Text('Error: $error')),
                data: (emails) {
                  if (emails.isEmpty) {
                    return const EmptyState(
                      icon: LucideIcons.inbox,
                      title: 'No results found',
                      message: 'Try adjusting your search keywords.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: emails.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return EmailListTile(
                        email: emails[index],
                        category: CategoryType.realPerson, // Generic fallback
                      );
                    },
                  );
                },
              ),
    );
  }
}
