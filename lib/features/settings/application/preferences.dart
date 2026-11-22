import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../shared/presentation/date_style.dart';
import '../data/settings_repository.dart';

/// Light or dark appearance (Settings → Appearance).
enum ThemeChoice {
  /// Follows the device.
  system,
  light,
  dark;

  static ThemeChoice parse(String? name) =>
      values.where((t) => t.name == name).firstOrNull ?? system;
}

/// The user's preferences (Settings, M3.9a), stored in `app_settings`.
final class AppPreferences {
  const AppPreferences({
    this.theme = ThemeChoice.system,
    this.reduceTransparency = false,
    this.dateStyle = DateStyle.monthFirst,
    this.remindersOn = true,
  });

  final ThemeChoice theme;

  /// Glass surfaces drawn opaque (GlassScope).
  final bool reduceTransparency;

  final DateStyle dateStyle;

  /// Reminders for recurring items. Off cancels every scheduled
  /// notification; each item keeps its own reminder setting for when they
  /// are turned on again.
  final bool remindersOn;

  AppPreferences copyWith({
    ThemeChoice? theme,
    bool? reduceTransparency,
    DateStyle? dateStyle,
    bool? remindersOn,
  }) => AppPreferences(
    theme: theme ?? this.theme,
    reduceTransparency: reduceTransparency ?? this.reduceTransparency,
    dateStyle: dateStyle ?? this.dateStyle,
    remindersOn: remindersOn ?? this.remindersOn,
  );

  @override
  bool operator ==(Object other) =>
      other is AppPreferences &&
      other.theme == theme &&
      other.reduceTransparency == reduceTransparency &&
      other.dateStyle == dateStyle &&
      other.remindersOn == remindersOn;

  @override
  int get hashCode =>
      Object.hash(theme, reduceTransparency, dateStyle, remindersOn);
}

/// The saved preferences. Loaded once the database is open; unknown or
/// damaged values fall back to the defaults, never to an error.
final preferencesProvider =
    AsyncNotifierProvider<PreferencesNotifier, AppPreferences>(
      PreferencesNotifier.new,
    );

class PreferencesNotifier extends AsyncNotifier<AppPreferences> {
  @override
  Future<AppPreferences> build() async {
    await ref.watch(databaseProvider.future);
    final settings = ref.read(settingsRepositoryProvider);
    return _applied(
      AppPreferences(
        theme: ThemeChoice.parse(await settings.read(SettingKeys.theme)),
        reduceTransparency:
            await settings.read(SettingKeys.reduceTransparency) == 'true',
        dateStyle: DateStyle.parse(await settings.read(SettingKeys.dateFormat)),
        remindersOn: await settings.read(SettingKeys.reminders) != 'false',
      ),
    );
  }

  AppPreferences get _current => state.value ?? const AppPreferences();

  Future<void> setTheme(ThemeChoice theme) =>
      _save(_current.copyWith(theme: theme), SettingKeys.theme, theme.name);

  Future<void> setReduceTransparency(bool on) => _save(
    _current.copyWith(reduceTransparency: on),
    SettingKeys.reduceTransparency,
    '$on',
  );

  Future<void> setDateStyle(DateStyle style) => _save(
    _current.copyWith(dateStyle: style),
    SettingKeys.dateFormat,
    style.name,
    // The way dates are written belongs to the person, not the device.
    scope: SettingScope.profile,
  );

  Future<void> setRemindersOn(bool on) =>
      _save(_current.copyWith(remindersOn: on), SettingKeys.reminders, '$on');

  /// Writes first, then shows the change, so the screen never shows a
  /// preference that was not saved.
  Future<void> _save(
    AppPreferences next,
    String key,
    String value, {
    SettingScope scope = SettingScope.device,
  }) async {
    await ref.read(settingsRepositoryProvider).write(key, value, scope: scope);
    state = AsyncData(_applied(next));
  }

  /// Makes [prefs]' date format the one dates are written in, before any
  /// screen or provider reading the new preferences recomputes.
  static AppPreferences _applied(AppPreferences prefs) {
    DateStyle.current = prefs.dateStyle;
    return prefs;
  }
}
