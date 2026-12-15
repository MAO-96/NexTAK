import '../l10n/app_localizations.dart';
import 'route_bridge.dart';

/// 把轉彎指示代碼組成目前語系的文字（Rust 核心只給代碼，ADR-017）。

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _action(AppLocalizations t, ManeuverDto m) {
  switch (m.kind) {
    case ManeuverKindDto.depart:
      return t.navActionDepart;
    case ManeuverKindDto.arrive:
      return t.navActionArrive;
    case ManeuverKindDto.roundabout:
      return t.navActionRoundabout(m.exit ?? 1);
    case ManeuverKindDto.rampOn:
      return t.navActionRampOn;
    case ManeuverKindDto.rampOff:
      return t.navActionRampOff;
    case ManeuverKindDto.merge:
      return t.navActionMerge;
    case ManeuverKindDto.fork:
      return switch (m.modifier) {
        ModifierDto.slightLeft ||
        ModifierDto.left ||
        ModifierDto.sharpLeft => t.navActionKeepLeft,
        _ => t.navActionKeepRight,
      };
    case ManeuverKindDto.continue_:
      return t.navActionContinue;
    case ManeuverKindDto.turn:
      return switch (m.modifier) {
        ModifierDto.slightLeft => t.navActionSlightLeft,
        ModifierDto.left => t.navActionLeft,
        ModifierDto.sharpLeft => t.navActionSharpLeft,
        ModifierDto.slightRight => t.navActionSlightRight,
        ModifierDto.right => t.navActionRight,
        ModifierDto.sharpRight => t.navActionSharpRight,
        ModifierDto.uTurn => t.navActionUTurn,
        _ => t.navActionContinue,
      };
  }
}

String _text(AppLocalizations t, ManeuverDto m) {
  final action = _action(t, m);
  final road = m.road;
  return road == null || road.isEmpty || m.kind == ManeuverKindDto.arrive
      ? action
      : t.navOnto(action, road);
}

/// 指示文字，例如「右轉進入中山路」「Turn right onto Main St」。
String maneuverText(AppLocalizations t, ManeuverDto m) => _cap(_text(t, m));

/// 距離文字（公尺取整到 10，1 公里以上用公里）。
String distanceText(AppLocalizations t, double meters) {
  if (meters < 1000) {
    final m = meters < 50 ? meters.round() : (meters / 10).round() * 10;
    return t.distanceMeters(m);
  }
  return t.distanceKm((meters / 1000).toStringAsFixed(1));
}

/// 時間長度文字（例如「1 小時 5 分」「12 分」）。
String durationText(AppLocalizations t, double seconds) {
  final mins = (seconds / 60).ceil();
  if (mins < 60) return t.durationMinutes(mins);
  return t.durationHoursMinutes(mins ~/ 60, mins % 60);
}

/// 帶距離的語音提示，例如「300 公尺後右轉進入中山路」。
String spokenInstruction(AppLocalizations t, ManeuverDto m, double? meters) {
  if (meters == null) return maneuverText(t, m);
  return _cap(t.navInDistance(distanceText(t, meters), _text(t, m)));
}
