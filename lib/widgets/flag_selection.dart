import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' show Epsg3857;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../models/zone_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/geo.dart';
import 'map_surface.dart';

/// Picking the place to flag, like taking a screenshot: the user drags a box
/// over it and its centre is the flag. The map looks straight down with
/// north up meanwhile, centred on [user] at [zoom], so screen points turn
/// into places with Web Mercator, the projection both maps use.
/// (google_maps_flutter_web's own conversion ignores tilt and heading.)
class FlagSelection extends StatefulWidget {
  final LatLng user;
  final double zoom;

  /// Metres from [user] a flag may be.
  final double reach;
  final ValueChanged<LatLng> onPicked;
  final VoidCallback onCancel;

  const FlagSelection({
    super.key,
    required this.user,
    required this.zoom,
    required this.reach,
    required this.onPicked,
    required this.onCancel,
  });

  /// Room left round the circle: the bar at the top, Google's marks at the
  /// bottom and the screen edges.
  static const double _top = 2 * AppSpacing.screenEdge + AppSizes.minTapTarget;

  /// The whole zoom at which the circle of [reach] round [user] fits [size].
  /// Whole, because a Google raster map rounds fractional zooms, which would
  /// put the box's centre in the wrong place.
  static double fitZoom(Size size, LatLng user, double reach) {
    final radius = math.min(
      size.width / 2 - AppSpacing.screenEdge,
      size.height / 2 - _top,
    );
    final metresPerPixel = reach / radius;
    return (math.log(
              metresPerPixelAtZoom0 *
                  math.cos(user.latitude * math.pi / 180) /
                  metresPerPixel,
            ) /
            math.ln2)
        .floorToDouble();
  }

  @override
  State<FlagSelection> createState() => _FlagSelectionState();
}

class _FlagSelectionState extends State<FlagSelection> {
  static const _crs = Epsg3857();
  Offset? _from;
  Offset? _to;

  Offset _toScreen(LatLng point, Size size) =>
      _crs.latLngToOffset(point, widget.zoom) -
      _crs.latLngToOffset(widget.user, widget.zoom) +
      size.center(Offset.zero);

  LatLng _toPlace(Offset point, Size size) => _crs.offsetToLatLng(
    point -
        size.center(Offset.zero) +
        _crs.latLngToOffset(widget.user, widget.zoom),
    widget.zoom,
  );

  @override
  Widget build(BuildContext context) => PointerInterceptor(
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onCancel,
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final centre = _toScreen(widget.user, size);
            final edge = _toScreen(
              LatLng(
                widget.user.latitude + widget.reach / metresPerDegree,
                widget.user.longitude,
              ),
              size,
            );
            final box = _from == null ? null : Rect.fromPoints(_from!, _to!);
            final picked = box == null ? null : _toPlace(box.center, size);
            final inside =
                picked != null &&
                Zone.calculateDistance(widget.user, picked) <= widget.reach;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (details) =>
                  setState(() => _from = _to = details.localPosition),
              onPanUpdate: (details) =>
                  setState(() => _to = details.localPosition),
              onPanEnd: (_) {
                if (inside) widget.onPicked(picked);
                setState(() => _from = _to = null);
              },
              child: CustomPaint(
                size: size,
                painter: _SelectionPainter(
                  circle: Rect.fromCircle(
                    center: centre,
                    radius: (edge - centre).distance,
                  ),
                  box: box,
                  inside: inside,
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: AppSpacing.screenEdge,
                      left: AppSpacing.screenEdge,
                      right: AppSpacing.screenEdge,
                      child: Center(
                        child: MapSurface(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.xs,
                              AppSpacing.xs,
                              AppSpacing.xs,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: AppSpacing.md,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Drag over the place you want to flag, '
                                    'inside the circle',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.onPrimary,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: widget.onCancel,
                                  style: TextButton.styleFrom(
                                    backgroundColor: AppColors.chromeRaised,
                                    foregroundColor: AppColors.onPrimary,
                                  ),
                                  child: const Text('Cancel'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (box != null)
                      // Beside the box, on the side with more room.
                      Positioned(
                        left: box.center.dx < size.width / 2
                            ? box.right + AppSpacing.md
                            : null,
                        right: box.center.dx < size.width / 2
                            ? null
                            : size.width - box.left + AppSpacing.md,
                        top: box.center.dy - AppSpacing.md,
                        child: MapSurface(
                          radius: AppRadius.small,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md - AppSpacing.xs,
                              vertical: AppSpacing.sm,
                            ),
                            child: Text(
                              inside
                                  ? 'Release to flag this place'
                                  : 'Move it inside the circle',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _SelectionPainter extends CustomPainter {
  final Rect circle;
  final Rect? box;
  final bool inside;

  const _SelectionPainter({
    required this.circle,
    required this.box,
    required this.inside,
  });

  static const double _handle = AppSpacing.md - AppSpacing.xs;
  static const double _arm = AppSpacing.lg;
  static const double _ring = AppSpacing.sm;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(circle),
      Paint()..color = AppColors.scrim,
    );
    final dash = Paint()
      ..color = AppColors.linkOnDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final metric in (Path()..addOval(circle)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += AppSpacing.md) {
        canvas.drawPath(metric.extractPath(d, d + AppSpacing.sm), dash);
      }
    }

    final box = this.box;
    if (box == null) return;
    final edge = inside ? AppColors.onPrimary : AppColors.danger;
    canvas
      ..drawRect(
        box,
        Paint()
          ..color = (inside ? AppColors.linkOnDark : AppColors.danger)
              .withValues(alpha: 0.14),
      )
      ..drawRect(
        box,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    for (final corner in [
      box.topLeft,
      box.topRight,
      box.bottomLeft,
      box.bottomRight,
    ]) {
      final handle = Rect.fromCenter(
        center: corner,
        width: _handle,
        height: _handle,
      );
      canvas
        ..drawRect(handle, Paint()..color = AppColors.onPrimary)
        ..drawRect(
          handle,
          Paint()
            ..color = AppColors.chrome
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
    }
    // The crosshair: primary on a white outline, so it reads on any map.
    final c = box.center;
    for (final (colour, width) in [
      (AppColors.onPrimary, 5.0),
      (inside ? AppColors.primaryActive : AppColors.danger, 2.5),
    ]) {
      final line = Paint()
        ..color = colour
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final direction in [
        const Offset(0, -1),
        const Offset(0, 1),
        const Offset(-1, 0),
        const Offset(1, 0),
      ]) {
        canvas.drawLine(
          c + direction * (_ring + AppSpacing.xs),
          c + direction * (_ring + AppSpacing.xs + _arm),
          line,
        );
      }
      canvas.drawCircle(c, _ring, line);
    }
  }

  @override
  bool shouldRepaint(_SelectionPainter old) =>
      old.circle != circle || old.box != box || old.inside != inside;
}
