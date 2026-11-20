import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router.dart';
import 'shell/app_shortcuts.dart';

/// Temporary brand seed until the design system lands (M1.2).
const _seed = Color(0xFF4F6352); // Sage 700, docs/BRAND_IDENTITY.md §4

class CentsyApp extends ConsumerWidget {
  const CentsyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Centsy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: _seed),
      darkTheme: ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark),
      routerConfig: router,
      builder: (context, child) =>
          AppShortcuts(router: router, child: child ?? const SizedBox()),
    );
  }
}
