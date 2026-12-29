import 'package:flutter/material.dart';

class OceanThemePalette {
  final String id;
  final String name;
  final String subtitle;
  final int cost;
  final Color topColor;
  final Color midColor;
  final Color bottomColor;
  final Color nightTopColor;
  final Color nightBottomColor;
  final Color accentColor;
  final Color cardSurface;

  const OceanThemePalette({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.cost,
    required this.topColor,
    required this.midColor,
    required this.bottomColor,
    required this.nightTopColor,
    required this.nightBottomColor,
    required this.accentColor,
    required this.cardSurface,
  });

  LinearGradient backgroundGradient({bool isNightCompleted = false}) {
    if (isNightCompleted) {
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [nightTopColor, midColor.withValues(alpha: 0.85), nightBottomColor],
      );
    }
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [topColor, midColor, bottomColor],
    );
  }
}

class OceanThemes {
  static const List<OceanThemePalette> catalog = [
    OceanThemePalette(
      id: 'classic_deep',
      name: 'Classic Deep Ocean',
      subtitle: 'Calm Pacific twilight blues',
      cost: 0,
      topColor: Color(0xFF125E82),
      midColor: Color(0xFF0D4F6E),
      bottomColor: Color(0xFF062637),
      nightTopColor: Color(0xFF0A263B),
      nightBottomColor: Color(0xFF03131F),
      accentColor: Color(0xFF4FC3F7),
      cardSurface: Color(0xFF0F5570),
    ),
    OceanThemePalette(
      id: 'sunlight_coral',
      name: 'Sunlight Coral',
      subtitle: 'Warm reef sunbeams & turquoise shallows',
      cost: 10,
      topColor: Color(0xFF1B7B8F),
      midColor: Color(0xFF0F5B73),
      bottomColor: Color(0xFF082E42),
      nightTopColor: Color(0xFF0E2B42),
      nightBottomColor: Color(0xFF051524),
      accentColor: Color(0xFFFFB74D),
      cardSurface: Color(0xFF13637A),
    ),
    OceanThemePalette(
      id: 'kelp_forest',
      name: 'Kelp Forest',
      subtitle: 'Emerald coastal currents & sea glass',
      cost: 15,
      topColor: Color(0xFF146E63),
      midColor: Color(0xFF0C4F48),
      bottomColor: Color(0xFF052725),
      nightTopColor: Color(0xFF082E2C),
      nightBottomColor: Color(0xFF031716),
      accentColor: Color(0xFF64FFDA),
      cardSurface: Color(0xFF115C54),
    ),
    OceanThemePalette(
      id: 'bioluminescent_abyss',
      name: 'Bioluminescent Abyss',
      subtitle: 'Midnight indigo with glowing plankton ripples',
      cost: 20,
      topColor: Color(0xFF143C75),
      midColor: Color(0xFF0B254D),
      bottomColor: Color(0xFF041026),
      nightTopColor: Color(0xFF081B3D),
      nightBottomColor: Color(0xFF020917),
      accentColor: Color(0xFF00E5FF),
      cardSurface: Color(0xFF103160),
    ),
    OceanThemePalette(
      id: 'aurora_arctic',
      name: 'Aurora Arctic',
      subtitle: 'Polar starlight & northern aurora shimmer',
      cost: 25,
      topColor: Color(0xFF1E5B7A),
      midColor: Color(0xFF163D63),
      bottomColor: Color(0xFF091B33),
      nightTopColor: Color(0xFF102847),
      nightBottomColor: Color(0xFF050F1F),
      accentColor: Color(0xFF80CBC4),
      cardSurface: Color(0xFF1A4970),
    ),
  ];

  static OceanThemePalette byId(String? id) {
    for (final item in catalog) {
      if (item.id == id) return item;
    }
    return catalog.first;
  }
}
