import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/ui/login_screen.dart';
import '../features/inbox/ui/compose_screen.dart';
import '../features/inbox/ui/email_detail_screen.dart';
import '../features/inbox/ui/folder_screen.dart';
import '../features/inbox/ui/home_screen.dart';
import '../features/inbox/ui/search_screen.dart';
import '../features/settings/ui/settings_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', redirect: (context, state) => '/login'),
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/search',
      builder: (context, state) => const SearchScreen(),
    ),
    GoRoute(
      path: '/compose',
      builder: (context, state) => const ComposeScreen(),
    ),
    GoRoute(
      path: '/folder/:id',
      builder: (context, state) => FolderScreen(folderId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/email/:id',
      pageBuilder: (context, state) {
        final id = state.pathParameters['id']!;
        final category = state.uri.queryParameters['category'];
        return MaterialPage(
          child: EmailDetailScreen(emailId: id, categoryId: category),
        );
      },
    ),
  ],
);
