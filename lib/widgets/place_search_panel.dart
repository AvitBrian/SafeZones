import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart' show BoneMock;
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/place.dart';
import '../services/place_search.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_icons.dart';
import 'glass.dart';
import 'skeleton.dart';

class PlaceSearchPanel extends StatefulWidget {
  final LatLng? near;
  final bool dark;
  final ValueChanged<Place> onPicked;
  final VoidCallback onClose;

  /// Over the website's search box, instead of across the top of the screen.
  final bool dropdown;

  const PlaceSearchPanel({
    super.key,
    this.near,
    required this.dark,
    required this.onPicked,
    required this.onClose,
    this.dropdown = false,
  });

  static const Duration typingPause = Duration(milliseconds: 300);

  @override
  State<PlaceSearchPanel> createState() => _PlaceSearchPanelState();
}

class _PlaceSearchPanelState extends State<PlaceSearchPanel> {
  final PlaceSearch _search = PlaceSearch.shared;
  final TextEditingController _query = TextEditingController();
  Timer? _pause;
  List<PlaceSuggestion> _results = const [];
  String _searched = '';
  bool _loading = false;
  bool _failed = false;
  bool _pressSearch = false;

  @override
  void dispose() {
    _pause?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _pause?.cancel();
    setState(() {});
    if (text.trim().length < 2) {
      setState(() {
        _results = const [];
        _searched = '';
        _loading = false;
        _failed = false;
        _pressSearch = false;
      });
      return;
    }
    _pause = Timer(PlaceSearchPanel.typingPause, () => _run(text.trim()));
  }

  Future<void> _run(String query, {bool typed = true}) async {
    setState(() => _loading = true);
    final results = await _search.suggest(
      query,
      near: widget.near,
      typed: typed,
    );
    // A newer search may have started while this one was running.
    if (!mounted || query != _query.text.trim()) return;
    setState(() {
      _loading = false;
      _searched = query;
      _pressSearch = results == null && typed && _search.typingPaused;
      _failed = results == null && !_pressSearch;
      _results = results ?? const [];
    });
  }

  Future<void> _pick(PlaceSuggestion suggestion) async {
    setState(() => _loading = true);
    final place = await _search.details(suggestion);
    if (!mounted) return;
    if (place != null) {
      widget.onPicked(place);
      return;
    }
    setState(() {
      _loading = false;
      _failed = true;
    });
  }

  String get _message {
    if (_pressSearch) return 'Press search on the keyboard to look it up.';
    if (_failed) {
      return "Search isn't available right now. Check your connection.";
    }
    if (_query.text.trim().length < 2) {
      return 'Type a neighbourhood, street or landmark.';
    }
    if (!_loading && _searched.isNotEmpty && _results.isEmpty) {
      return 'No places match "$_searched".';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    final text = AppColors.glassText(dark);
    final muted = AppTextStyles.bodySmall.copyWith(
      color: AppColors.glassMuted(dark),
    );
    final dropdown = widget.dropdown;
    final room = dropdown
        ? AppSizes.searchResultsHeight
        : MediaQuery.sizeOf(context).height -
              MediaQuery.viewInsetsOf(context).bottom -
              AppSpacing.md;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: room),
        child: Glass(
          dark: dark,
          radius: dropdown ? AppRadius.panel : BorderRadius.zero,
          tint: dropdown ? AppColors.chrome : null,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xs,
            dropdown ? 0 : MediaQuery.paddingOf(context).top,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Close search',
                    color: text,
                    icon: const Icon(AppIcons.back),
                    onPressed: widget.onClose,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _query,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: _onChanged,
                      onSubmitted: (query) => _run(query.trim(), typed: false),
                      style: AppTextStyles.body.copyWith(color: text),
                      decoration: InputDecoration(
                        hintText: 'Search a place',
                        hintStyle: TextStyle(color: AppColors.glassMuted(dark)),
                        border: InputBorder.none,
                        suffixIcon: _query.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear',
                                color: text,
                                icon: const Icon(AppIcons.close),
                                onPressed: () {
                                  _query.clear();
                                  _onChanged('');
                                },
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: [
                    if (_message.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Text(_message, style: muted),
                      ),
                    // While a search or a picked place loads, the results
                    // show as rows still loading.
                    LoadingRows(
                      dark: dark,
                      enabled: _loading,
                      child: Column(
                        children: [
                          for (final place
                              in _results.isEmpty && _loading
                                  ? List.filled(
                                      3,
                                      PlaceSuggestion(
                                        name: BoneMock.chars(16),
                                        detail: BoneMock.chars(24),
                                        center: const LatLng(0, 0),
                                        source: '',
                                        osmType: '',
                                        osmId: 0,
                                      ),
                                    )
                                  : _results)
                            ListTile(
                              leading: Icon(
                                AppIcons.place,
                                color: AppColors.glassAccent(dark),
                              ),
                              title: Text(
                                place.name,
                                style: AppTextStyles.body.copyWith(
                                  color: text,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: place.detail.isEmpty
                                  ? null
                                  : Text(
                                      place.detail,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: muted,
                                    ),
                              onTap: _loading ? null : () => _pick(place),
                            ),
                        ],
                      ),
                    ),
                    if (_results.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Text(
                          switch (_results.first.source) {
                            'google' => 'Powered by Google',
                            'geoapify' =>
                              'Powered by Geoapify. '
                                  'Map data © OpenStreetMap contributors.',
                            _ =>
                              'Search by Photon and Nominatim. '
                                  'Map data © OpenStreetMap contributors.',
                          },
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.glassMuted(dark),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
