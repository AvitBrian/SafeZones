import 'package:flutter/widgets.dart';

/// Phosphor icons (phosphoricons.com, MIT, see
/// assets/fonts/PHOSPHOR_LICENSE.txt), bundled as two fonts.
class AppIcons {
  AppIcons._();

  static const String _regular = 'PhosphorRegular';
  static const String _fill = 'PhosphorFill';

  static const IconData search = IconData(0xe30c, fontFamily: _regular);
  static const IconData add = IconData(0xe3d4, fontFamily: _regular);
  static const IconData settings = IconData(0xe272, fontFamily: _regular);
  static const IconData settingsFill = IconData(0xe272, fontFamily: _fill);
  static const IconData alerts = IconData(0xe324, fontFamily: _regular);
  static const IconData alertsFill = IconData(0xe324, fontFamily: _fill);
  static const IconData alertsOff = IconData(0xe45a, fontFamily: _regular);
  static const IconData predictions = IconData(0xe6a2, fontFamily: _regular);
  static const IconData predictionsFill = IconData(0xe6a2, fontFamily: _fill);
  static const IconData myLocation = IconData(0xeade, fontFamily: _regular);
  static const IconData myLocationFill = IconData(0xeade, fontFamily: _fill);
  static const IconData locating = IconData(0xedd8, fontFamily: _regular);
  static const IconData locationFixed = IconData(0xedd6, fontFamily: _regular);
  static const IconData locationOff = IconData(0xedd4, fontFamily: _regular);
  static const IconData sos = IconData(0xe9b8, fontFamily: _fill);
  static const IconData back = IconData(0xe138, fontFamily: _regular);
  static const IconData phone = IconData(0xe3b8, fontFamily: _fill);
  static const IconData chat = IconData(0xe16e, fontFamily: _fill);
  static const IconData person = IconData(0xe4c2, fontFamily: _fill);
  static const IconData personOutline = IconData(0xe4c2, fontFamily: _regular);
  static const IconData profile = IconData(0xe4c4, fontFamily: _regular);
  static const IconData chevronRight = IconData(0xe13a, fontFamily: _regular);
  static const IconData chevronDown = IconData(0xe136, fontFamily: _regular);
  static const IconData close = IconData(0xe4f6, fontFamily: _regular);
  static const IconData check = IconData(0xe182, fontFamily: _regular);
  static const IconData arrowForward = IconData(0xe06c, fontFamily: _regular);
  static const IconData delete = IconData(0xe4a6, fontFamily: _regular);
  static const IconData info = IconData(0xe2ce, fontFamily: _regular);
  static const IconData place = IconData(0xe316, fontFamily: _regular);
  static const IconData explore = IconData(0xe1c8, fontFamily: _regular);

  /// Developer test location.
  static const IconData flask = IconData(0xe79e, fontFamily: _regular);
  static const IconData thumbsUp = IconData(0xe48e, fontFamily: _regular);
  static const IconData thumbsUpFill = IconData(0xe48e, fontFamily: _fill);
  static const IconData thumbsDown = IconData(0xe48c, fontFamily: _regular);
  static const IconData thumbsDownFill = IconData(0xe48c, fontFamily: _fill);
  static const IconData warning = IconData(0xe4e0, fontFamily: _fill);
  static const IconData warningOutline = IconData(0xe4e0, fontFamily: _regular);
  static const IconData email = IconData(0xe218, fontFamily: _regular);
  static const IconData lock = IconData(0xe308, fontFamily: _regular);
  static const IconData visible = IconData(0xe220, fontFamily: _regular);
  static const IconData hidden = IconData(0xe224, fontFamily: _regular);
  static const IconData safePlaces = IconData(0xe40c, fontFamily: _regular);
  static const IconData safePlacesFill = IconData(0xe40c, fontFamily: _fill);
  static const IconData walk = IconData(0xe73a, fontFamily: _regular);
  static const IconData sun = IconData(0xe472, fontFamily: _fill);
  static const IconData moon = IconData(0xe330, fontFamily: _fill);
}
