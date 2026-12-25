/// The 10 authoritative preset themes for NEXA Player plus custom HSL theme.
enum ThemePreset {
  nexaEmerald,
  midnightBlack,
  deepSpace,
  sakura,
  girlyPink,
  oceanBlue,
  forestGreen,
  lava,
  daylight,
  neonPurple,
  custom;

  /// Obsidian alias for midnightBlack.
  static const ThemePreset obsidian = ThemePreset.midnightBlack;

  /// User-facing display name.
  String get displayName => switch (this) {
        nexaEmerald => 'Navara Emerald',
        midnightBlack => 'Midnight Black',
        deepSpace => 'Deep Space',
        sakura => 'Sakura',
        girlyPink => 'Girly Pink',
        oceanBlue => 'Ocean Blue',
        forestGreen => 'Forest Green',
        lava => 'Lava',
        daylight => 'Daylight',
        neonPurple => 'Neon Purple',
        custom => 'Custom HSL',
      };

  /// Whether this preset uses pure AMOLED pitch black (#000000).
  bool get isOledBlack => this == midnightBlack;

  /// Serialization key matching StorageKeys and E2E test strings.
  String get storageValue => name;

  /// Parse from storage string with safe fallback to nexaEmerald.
  static ThemePreset fromString(String? value) {
    if (value == null || value.trim().isEmpty) {
      return ThemePreset.nexaEmerald;
    }
    final normalized = value.trim().toLowerCase();
    for (final preset in ThemePreset.values) {
      if (preset.name.toLowerCase() == normalized) {
        return preset;
      }
    }
    return ThemePreset.nexaEmerald;
  }
}
