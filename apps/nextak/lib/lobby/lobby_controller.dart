import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../room/venue_api.dart';
import '../tak/tak_settings.dart' show SecretStore;
import 'lobby_api.dart';

/// 大廳的登入狀態與場地清單。
class LobbyController extends ChangeNotifier {
  LobbyController({
    required this.rootDir,
    required this.secrets,
    LobbyApi Function(Uri server)? connect,
  }) : _connect = connect ?? LobbyApi.new;

  /// 與房間共用的資料夾；伺服器網址存 `lobby.json`，登入權杖存 [secrets]。
  final Directory rootDir;
  final SecretStore secrets;
  final LobbyApi Function(Uri server) _connect;

  static const _tokenKey = 'lobby.token';

  LobbyApi? _api;
  Account? _account;
  List<ManagedVenue> _managed = const [];
  List<LobbyVenue> _venues = const [];
  List<PlayerSession> _playerSessions = const [];
  bool _busy = false;
  String? _errorCode;

  /// 登入後的服務用戶端；未登入為 null。
  LobbyApi? get api => _api?.token == null ? null : _api;
  Account? get account => _account;
  Uri? get server => _api?.server;
  List<ManagedVenue> get managed => _managed;
  List<LobbyVenue> get venues => _venues;

  /// 玩家自辦的公開場次。
  List<PlayerSession> get playerSessions => _playerSessions;
  bool get busy => _busy;
  String? get errorCode => _errorCode;

  File get _file => File('${rootDir.path}/lobby.json');

  Future<void> init() async {
    try {
      final j = jsonDecode(await _file.readAsString());
      if (j case {'server': final String s}) {
        final u = parseServer(s);
        if (u != null) {
          _api = _connect(u).withToken(await secrets.read(_tokenKey));
        }
      }
    } on FileSystemException {
      // 尚未使用過大廳。
    } on FormatException {
      // 檔案損壞：當作尚未登入。
    }
    notifyListeners();
  }

  /// 使用者輸入的伺服器位址；沒寫 `https://` 時自動補上。不安全或無效時回傳 null。
  static Uri? parseServer(String text) {
    var s = text.trim();
    if (s.isEmpty) return null;
    if (!s.contains('://')) s = 'https://$s';
    final u = Uri.tryParse(s);
    if (u == null || u.host.isEmpty || u.userInfo.isNotEmpty) return null;
    if (!EntryCode.isSecure(u)) return null;
    return Uri(scheme: u.scheme, host: u.host, port: u.port);
  }

  /// 登入；[callsign] 有值時註冊新帳號。
  Future<bool> signIn(
    String server,
    String login,
    String password, {
    String? callsign,
  }) => _run(() async {
    final u = parseServer(server);
    if (u == null) throw const RoomApiException('LOBBY_SERVER_INVALID');
    final api = _connect(u);
    final token = callsign == null
        ? await api.login(login.trim(), password)
        : await api.register(login.trim(), password, callsign.trim());
    await rootDir.create(recursive: true);
    await _file.writeAsString(jsonEncode({'server': '$u'}));
    await secrets.write(_tokenKey, token);
    _api = api.withToken(token);
    await _load();
  });

  /// 重新讀取場地、房間人數與自己管理的場地。
  Future<bool> refresh() => _run(_load);

  Future<void> _load() async {
    final api = this.api;
    if (api == null) return;
    final (me, venues, sessions) = await (
      api.me(),
      api.lobby(),
      api.playerSessions(),
    ).wait;
    _playerSessions = sessions;
    _account = me.$1;
    _managed = me.$2;
    _venues = venues;
  }

  Future<void> signOut() async {
    final api = this.api;
    await _forget();
    notifyListeners();
    try {
      await api?.logout();
    } on RoomApiException {
      // 離線也能登出；伺服器上的登入會自行到期。
    }
  }

  Future<bool> deleteAccount() => _run(() async {
    await api?.deleteAccount();
    await _forget();
  });

  Future<void> _forget() async {
    await secrets.write(_tokenKey, null);
    _api = _api?.withToken(null);
    _account = null;
    _managed = const [];
    _venues = const [];
    _playerSessions = const [];
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _errorCode = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on ParallelWaitError<Object?, Object?> catch (e) {
      await _failed(_firstError(e.errors));
    } on RoomApiException catch (e) {
      await _failed(e);
    } finally {
      _busy = false;
      notifyListeners();
    }
    return false;
  }

  static RoomApiException _firstError(Object? errors) {
    if (errors case (
      final AsyncError? a,
      final AsyncError? b,
      final AsyncError? c,
    )) {
      final e = (a ?? b ?? c)?.error;
      if (e is RoomApiException) return e;
    }
    return const RoomApiException('ROOM_SERVER');
  }

  Future<void> _failed(RoomApiException e) async {
    _errorCode = e.code;
    // 登入過期：回到登入畫面。
    if (e.code == 'UNAUTHORIZED') await _forget();
  }
}
