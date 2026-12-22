import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../room/room_page.dart' show roomErrorMessage;
import '../room/venue_api.dart';
import '../ui/theme.dart';

/// 大廳與場地管理的錯誤碼 → 介面文字。
String lobbyErrorMessage(AppLocalizations t, String code) => switch (code) {
  'LOBBY_SERVER_INVALID' => t.errLobbyServer,
  'LOGIN_FAILED' => t.errLoginFailed,
  'LOGIN_TAKEN' => t.errLoginTaken,
  'TOO_MANY_ATTEMPTS' => t.errTooManyAttempts,
  'UNAUTHORIZED' => t.errSignInAgain,
  'FORBIDDEN' => t.errVenueForbidden,
  'BAD_REQUEST' || 'FACTION_UNKNOWN' => t.errVenueInput,
  'NOT_FOUND' => t.errVenueNotFound,
  'VENUE_NOT_VERIFIED' => t.errVenueNotVerified,
  'TOO_MANY_ROOMS' => t.errTooManyRooms,
  'LAST_OWNER' => t.errLastOwner,
  _ => roomErrorMessage(t, code),
};

String roomStateLabel(AppLocalizations t, String state) => switch (state) {
  'active' => t.roomActive,
  'ended' => t.sessionEnded,
  _ => t.roomStandby,
};

/// 執行一個操作；失敗時以訊息列說明。成功時回傳 true。
Future<bool> runVenueAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  final t = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } on RoomApiException catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(lobbyErrorMessage(t, e.code))),
    );
    return false;
  }
}

/// 確認後才執行的操作。
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
}) async {
  final t = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('confirm'),
          onPressed: () => Navigator.pop(c, true),
          child: Text(title),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// 房間名稱、狀態與人數。
class RoomRow extends StatelessWidget {
  const RoomRow({
    super.key,
    required this.name,
    required this.state,
    required this.players,
    required this.capacity,
  });

  final String name;
  final String state;
  final int players;
  final int capacity;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final color = switch (state) {
      'active' => NexTakColors.ok,
      'ended' => NexTakColors.idle,
      _ => NexTakColors.warn,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(name, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Text(roomStateLabel(t, state), style: TextStyle(color: color)),
          const SizedBox(width: 16),
          Text(
            '$players / $capacity',
            style: TextStyle(
              fontFeatures: kTabular,
              color: players >= capacity
                  ? NexTakColors.warn
                  : NexTakColors.text,
            ),
          ),
        ],
      ),
    );
  }
}
