import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'ui/home_shell.dart';
import 'theme/reochi_theme.dart';

class CartBuddyApp extends ConsumerWidget {
  const CartBuddyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref
        .watch(appSettingsProvider)
        .maybeWhen(
          data: (settings) => switch (settings.themeMode) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          orElse: () => ThemeMode.system,
        );

    return MaterialApp(
      title: 'ReoChi',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ReoChiTheme.light,
      darkTheme: ReoChiTheme.dark,
      home: const HomeShell(),
    );
  }
}
