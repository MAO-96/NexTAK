import '../l10n/app_localizations.dart';

/// 隊伍顏色（TAK `<__group name>` 與 Meshtastic TAK 模組共用的值），順序與兩者的標準順序相同。
/// 值是對外協定字串，不翻譯；介面顯示用 [teamColorLabel]。
const teamColors = [
  'White',
  'Yellow',
  'Orange',
  'Magenta',
  'Red',
  'Maroon',
  'Purple',
  'Dark Blue',
  'Blue',
  'Cyan',
  'Teal',
  'Green',
  'Dark Green',
  'Brown',
];

/// 職務（TAK `<__group role>`）。
const teamRoles = [
  'Team Member',
  'Team Lead',
  'HQ',
  'Sniper',
  'Medic',
  'Forward Observer',
  'RTO',
  'K9',
];

const defaultTeam = 'Cyan';
const defaultRole = 'Team Member';

/// 地圖上的隊伍色（#RRGGBB）；不認得時為 null。
String? teamColorHex(String? team) => switch (team) {
  'White' => '#FFFFFF',
  'Yellow' => '#FFEB3B',
  'Orange' => '#FF9800',
  'Magenta' => '#E91E63',
  'Red' => '#F44336',
  'Maroon' => '#800000',
  'Purple' => '#9C27B0',
  'Dark Blue' => '#1A237E',
  'Blue' => '#2196F3',
  'Cyan' => '#00BCD4',
  'Teal' => '#009688',
  'Green' => '#4CAF50',
  'Dark Green' => '#1B5E20',
  'Brown' => '#795548',
  _ => null,
};

String teamColorLabel(AppLocalizations t, String team) => switch (team) {
  'White' => t.teamWhite,
  'Yellow' => t.teamYellow,
  'Orange' => t.teamOrange,
  'Magenta' => t.teamMagenta,
  'Red' => t.teamRed,
  'Maroon' => t.teamMaroon,
  'Purple' => t.teamPurple,
  'Dark Blue' => t.teamDarkBlue,
  'Blue' => t.teamBlue,
  'Cyan' => t.teamCyan,
  'Teal' => t.teamTeal,
  'Green' => t.teamGreen,
  'Dark Green' => t.teamDarkGreen,
  'Brown' => t.teamBrown,
  _ => team,
};

String teamRoleLabel(AppLocalizations t, String role) => switch (role) {
  'Team Member' => t.roleTeamMember,
  'Team Lead' => t.roleTeamLead,
  'HQ' => t.roleHq,
  'Sniper' => t.roleSniper,
  'Medic' => t.roleMedic,
  'Forward Observer' => t.roleForwardObserver,
  'RTO' => t.roleRto,
  'K9' => t.roleK9,
  _ => role,
};
