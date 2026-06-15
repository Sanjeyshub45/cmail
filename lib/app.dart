import 'package:flutter/material.dart';

import 'core/router.dart';
import 'core/theme.dart';

class CmailApp extends StatelessWidget {
  const CmailApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Cmail',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: appRouter,
    );
  }
}
