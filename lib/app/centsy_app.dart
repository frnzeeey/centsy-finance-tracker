import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/theme.dart';
import 'router.dart';
import 'shell/app_shortcuts.dart';

class CentsyApp extends ConsumerWidget {
  const CentsyApp({super.key});

  static final _light = buildCentsyTheme(Brightness.light);
  static final _dark = buildCentsyTheme(Brightness.dark);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Centsy',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
      builder: (context, child) =>
          AppShortcuts(router: router, child: child ?? const SizedBox()),
    );
  }
}
