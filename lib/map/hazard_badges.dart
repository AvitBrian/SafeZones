import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/hazard.dart';

/// Hazard and safe place badges. On iPhone they are Apple's SF Symbols,
/// drawn by iOS when the app runs (Apple's licence keeps copies out of the
/// repo); elsewhere the bundled Material Symbols images in assets/hazards.
class HazardBadges {
  HazardBadges._();

  static const _channel = MethodChannel('safezones/badges');
  static final Map<String, Future<Uint8List?>> _drawn = {};

  /// First name iOS knows wins; the later ones cover iOS 15.
  static const Map<HazardKind, List<String>> symbols = {
    HazardKind.road: [
      'car.side.rear.and.collision.and.car.side.front',
      'exclamationmark.triangle.fill'
    ],
    HazardKind.bus: ['bus.fill'],
    HazardKind.steep: ['mountain.2.fill', 'triangle.fill'],
    HazardKind.water: ['water.waves', 'drop.fill'],
    HazardKind.wild: ['tree.fill', 'leaf.fill'],
    HazardKind.police: ['light.beacon.max.fill', 'shield.fill'],
    HazardKind.health: ['cross.fill', 'cross.case.fill'],
    HazardKind.fire: ['flame.fill'],
    HazardKind.camera: ['gauge.with.dots.needle.67percent', 'speedometer'],
    HazardKind.cctv: ['web.camera.fill', 'video.fill'],
  };

  /// Background, then icon: amber for hazards, a colour per kind of help.
  static (Color, Color) colours(HazardKind kind) => switch (kind) {
        HazardKind.police => (const Color(0xFF1F4FD8), Colors.white),
        HazardKind.health => (const Color(0xFF138A4A), Colors.white),
        HazardKind.fire => (const Color(0xFFC62828), Colors.white),
        HazardKind.camera ||
        HazardKind.cctv =>
          (const Color(0xFF455A64), Colors.white),
        _ => (const Color(0xFFF2A900), const Color(0xFF1B1B1F)),
      };

  static String asset(HazardKind kind) => 'assets/hazards/${kind.name}.png';

  /// The kind an asset path from [asset] stands for, else null.
  static HazardKind? kindOf(String path) {
    final match = RegExp(r'^assets/hazards/(\w+)\.png$').firstMatch(path);
    return HazardKind.values.asNameMap()[match?.group(1)];
  }

  /// PNG bytes drawn by iOS at [size] points, or null to use [asset].
  static Future<Uint8List?> drawn(HazardKind kind, double size) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return SynchronousFuture<Uint8List?>(null);
    }
    final (background, foreground) = colours(kind);
    return _drawn['${kind.name}@$size'] ??= _channel
        .invokeMethod<Uint8List>('badge', {
          'names': symbols[kind],
          'size': size,
          'background': background.toARGB32(),
          'foreground': foreground.toARGB32(),
        })
        .catchError((Object e) {
          debugPrint('SF Symbol badge failed for ${kind.name}: $e');
          return null;
        });
  }
}

/// A marker or list image: the iOS badge for hazards, else the asset.
class MarkerImage extends StatelessWidget {
  final String asset;
  final double size;

  const MarkerImage(this.asset, {super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final kind = HazardBadges.kindOf(asset);
    final fallback = Image.asset(asset, width: size, height: size);
    if (kind == null) return fallback;
    return FutureBuilder<Uint8List?>(
      future: HazardBadges.drawn(kind, size),
      builder: (context, snapshot) => snapshot.data == null
          ? fallback
          : Image.memory(snapshot.data!, width: size, height: size),
    );
  }
}
