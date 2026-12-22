import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';

import '../models/hazard.dart';
import '../models/zone_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/distance_text.dart';
import 'alert_card.dart';
import 'alerts_sheet.dart';
import 'hazard_card.dart';
import 'map_surface.dart';
import 'notification_manager.dart';
import 'safe_places_sheet.dart';

final Color _muted = AppColors.glassMuted(true);
final Divider _divider = Divider(height: 1, color: AppColors.divider(true));

/// The tab bar's default indicator weight, which it adds under the tabs.
const double _underline = 2;
const List<String> _tabNames = ['Safe places', 'Dangers near you'];
const BoxConstraints _button = BoxConstraints.tightFor(
  width: AppSizes.minTapTarget,
  height: AppSizes.minTapTarget,
);

/// A small link: the actions and hints at the end of the card's rows.
Widget _link(
  IconData icon,
  String text, {
  Color color = AppColors.linkOnDark,
}) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(icon, size: AppSizes.iconSmall, color: color),
    const SizedBox(width: AppSpacing.xs),
    Text(
      text,
      style: AppTextStyles.caption.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    ),
  ],
);

Widget _linkButton(VoidCallback onPressed, Widget link) => TextButton(
  onPressed: onPressed,
  style: TextButton.styleFrom(
    padding: EdgeInsets.zero,
    minimumSize: Size.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  ),
  child: link,
);

/// The walking route, at the top of the card while it is shown.
class RouteStrip extends StatelessWidget {
  final String text;
  final VoidCallback onStop;

  const RouteStrip({super.key, required this.text, required this.onStop});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.route.withValues(alpha: 0.12),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.route,
              borderRadius: AppRadius.small,
            ),
            child: SizedBox.square(
              dimension: AppSizes.iconLarge,
              child: Icon(
                AppIcons.walk,
                size: AppSizes.iconSmall,
                color: AppColors.onRoute,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                Text(
                  text,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.onPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                _linkButton(onStop, _link(AppIcons.close, 'Stop directions')),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The website's card under the search bar: the safe places and every danger
/// around the user in two tabs, and the way to flag a place at the bottom.
/// An alarm opens the dangers.
class PlacesCard extends StatefulWidget {
  /// Above the tabs, such as the [RouteStrip].
  final List<Widget> banners;

  /// In the order shown.
  final List<Hazard> places;
  final bool loadingPlaces;

  /// Shown when there are no [places].
  final String noPlaces;

  /// Where [places] and [hazards] are measured from.
  final LatLng placesFrom;
  final String? walkingTo;
  final void Function(Hazard place) onPlaceSelected;
  final void Function(Hazard place) onWalk;

  final List<Zone> zones;
  final LatLng user;
  final String? userId;
  final List<Hazard> hazards;
  final void Function(Zone zone) onZoneSelected;
  final void Function(Hazard hazard) onHazardSelected;

  final VoidCallback onFlag;

  const PlacesCard({
    super.key,
    this.banners = const [],
    required this.places,
    required this.loadingPlaces,
    required this.noPlaces,
    required this.placesFrom,
    this.walkingTo,
    required this.onPlaceSelected,
    required this.onWalk,
    required this.zones,
    required this.user,
    required this.userId,
    required this.hazards,
    required this.onZoneSelected,
    required this.onHazardSelected,
    required this.onFlag,
  });

  @override
  State<PlacesCard> createState() => _PlacesCardState();
}

class _PlacesCardState extends State<PlacesCard>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() => setState(() {}));
  final _scroll = [ScrollController(), ScrollController()];
  bool _open = true;
  bool _moreBelow = false;

  @override
  void initState() {
    super.initState();
    NotificationManager.alertingZone.addListener(_onAlert);
  }

  @override
  void dispose() {
    NotificationManager.alertingZone.removeListener(_onAlert);
    _tabs.dispose();
    for (final scroll in _scroll) {
      scroll.dispose();
    }
    super.dispose();
  }

  void _onAlert() {
    if (NotificationManager.isShowing) {
      _open = true;
      _tabs.animateTo(1);
    }
    setState(() {});
  }

  bool _onScroll(Notification notification) {
    if (notification
        case ScrollMetricsNotification(:final metrics) ||
            ScrollUpdateNotification(:final metrics)) {
      final more = metrics.extentAfter > 0;
      if (more != _moreBelow) setState(() => _moreBelow = more);
    }
    return false;
  }

  Widget _row({
    required String picture,
    required String title,
    required String detail,
    Widget? votes,
    Widget? end,
    required VoidCallback onTap,
    bool alerting = false,
  }) {
    final detailText = Text(
      detail,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.caption.copyWith(color: _muted),
    );
    Widget withEnd(Widget start) => Row(
      spacing: AppSpacing.sm,
      children: [
        Expanded(child: start),
        ?end,
      ],
    );
    return Material(
      color: alerting
          ? AppColors.danger.withValues(alpha: 0.16)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSizes.minTapTarget + AppSpacing.sm,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              Image.asset(
                picture,
                width: AppSizes.iconLarge,
                height: AppSizes.iconLarge,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.onPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (votes == null)
                      withEnd(detailText)
                    else ...[
                      detailText,
                      withEnd(votes),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.sm + AppSpacing.xs,
      AppSpacing.md,
      AppSpacing.xs,
    ),
    child: Text(text, style: AppTextStyles.bodySmall.copyWith(color: _muted)),
  );

  List<Widget> _safePlaces() {
    final places = widget.places;
    return [
      _note(places.isEmpty ? widget.noPlaces : SafePlacesList.intro),
      if (places.isEmpty && widget.loadingPlaces)
        const Padding(
          padding: EdgeInsets.only(bottom: AppSpacing.md),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.linkOnDark),
          ),
        ),
      for (final place in places)
        _row(
          picture: place.kind.asset,
          title: place.title,
          detail: safePlaceDetail(place, widget.placesFrom),
          end: isHelpPlace(place)
              ? _linkButton(
                  () => widget.onWalk(place),
                  place.id == widget.walkingTo
                      ? _link(AppIcons.walk, 'Walking', color: AppColors.route)
                      : _link(AppIcons.walk, 'Walk there'),
                )
              : null,
          onTap: () => widget.onPlaceSelected(place),
        ),
    ];
  }

  List<Widget> _dangers(List<Danger> dangers) {
    final alerting = NotificationManager.alertingZone.value;
    return [
      if (dangers.isEmpty) _note('No reported danger'),
      for (final danger in dangers)
        switch (danger) {
          (zone: final zone?, :final metres, hazard: _) => _row(
            picture: AlertCard.picture(zone),
            title: AlertCard.cardTitle(zone),
            detail: AlertCard.cardDetail(zone, zoneDistanceText(metres)),
            votes: zone.isAiPrediction
                ? AlertCard.votes(zone, true, AppTextStyles.caption)
                : null,
            end: _link(
              zone.id == alerting ? AppIcons.alertsOff : AppIcons.place,
              AlertCard.cardHint(
                opensVote: AlertCard.opensVote(zone, widget.userId),
                alerting: zone.id == alerting,
              ),
            ),
            alerting: zone.id == alerting,
            onTap: () => AlertCard.open(
              context,
              zone,
              userId: widget.userId,
              alerting: zone.id == alerting,
              onSelected: widget.onZoneSelected,
            ),
          ),
          (hazard: final hazard!, :final metres, zone: _) => _row(
            picture: hazard.kind.asset,
            title: hazard.title,
            detail: HazardCard.detail(hazard.kind, hazardDistanceText(metres)),
            end: _link(AppIcons.info, 'Tap to see why'),
            onTap: () => widget.onHazardSelected(hazard),
          ),
        },
    ];
  }

  Widget _tab(String label, int count, {bool dot = false}) => Tab(
    height: AppSizes.minTapTarget - _underline,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: [
        if (dot)
          const DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.dangerOnDark,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(dimension: AppSpacing.sm),
          ),
        Text.rich(
          TextSpan(
            text: '$label ',
            children: [
              TextSpan(
                text: '$count',
                style: const TextStyle(fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dangers = dangersInOrder(
      zones: widget.zones,
      user: widget.user,
      hazards: widget.hazards,
      hazardsFrom: widget.placesFrom,
      alerting: NotificationManager.alertingZone.value,
    );
    final tab = _tabs.index;
    final list = tab == 0 ? _safePlaces() : _dangers(dangers);
    final tabs = Row(
      children: [
        Expanded(
          child: TabBar(
            controller: _tabs,
            labelColor: AppColors.onPrimary,
            unselectedLabelColor: _muted,
            indicator: const UnderlineTabIndicator(
              borderSide: BorderSide(
                color: AppColors.linkOnDark,
                width: _underline,
              ),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerHeight: 0,
            tabs: [
              _tab(_tabNames[0], widget.places.length),
              _tab(_tabNames[1], dangers.length, dot: dangers.isNotEmpty),
            ],
          ),
        ),
        // Kept off the card's rounded corner, which would cut its hover.
        Padding(
          padding: const EdgeInsets.only(right: AppSpacing.xs),
          child: IconButton(
            tooltip:
                '${_open ? 'Hide' : 'Show'} ${_tabNames[tab].toLowerCase()}',
            constraints: _button,
            color: _muted,
            icon: AnimatedRotation(
              turns: _open ? 0 : 0.5,
              duration: AppMotion.short,
              child: const Icon(AppIcons.chevronDown),
            ),
            onPressed: () => setState(() => _open = !_open),
          ),
        ),
      ],
    );
    final scroll = _scroll[tab];
    final body = NotificationListener<Notification>(
      onNotification: _onScroll,
      child: Scrollbar(
        controller: scroll,
        thumbVisibility: true,
        child: ShaderMask(
          // Fades the last row out while there is more to scroll to.
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [Colors.white, Colors.white, Colors.transparent],
            stops: [0, 1 - (_moreBelow ? AppSpacing.xl / rect.height : 0), 1],
          ).createShader(rect),
          blendMode: BlendMode.dstIn,
          child: ListView(
            key: ValueKey(tab),
            controller: scroll,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: list,
          ),
        ),
      ),
    );
    final sections = [
      ...widget.banners,
      tabs,
      if (_open) Flexible(child: body),
      Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: FilledButton.icon(
          onPressed: widget.onFlag,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.buttonFill(true),
            foregroundColor: AppColors.onButton(true),
            minimumSize: const Size.fromHeight(AppSizes.minTapTarget),
            visualDensity: VisualDensity.standard,
            iconSize: AppSizes.icon,
          ),
          icon: const Icon(AppIcons.add),
          label: const Text('Flag a place where you are'),
        ),
      ),
    ];
    return MapSurface(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, section) in sections.indexed) ...[
            if (i > 0) _divider,
            section,
          ],
        ],
      ),
    );
  }
}
