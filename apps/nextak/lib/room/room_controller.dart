import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../l10n/app_localizations.dart';
import '../tak/tak_bridge.dart' show JoinRequestDto;
import '../tak/tak_controller.dart';
import 'demo_session.dart';
import 'room_media.dart';
import 'room_store.dart';
import 'session_api.dart';
import 'venue_api.dart';

/// 入場、玩家自行開場、重開 App 自動回到房間、離開房間。
/// 房間內的收發由 [TakController] 處理。
class RoomController extends ChangeNotifier {
  RoomController({
    required this.tak,
    required this.api,
    required this.store,
    SessionApi? sessions,
    this.crypto = const RustSessionCrypto(),
    this.mediaDir,
    this.meshActive,
    this.pollEvery = const Duration(seconds: 3),
  }) : sessions = sessions ?? SessionApi() {
    tak.onRoomClosed = _onClosed;
  }

  final TakController tak;
  final VenueApi api;
  final RoomStore store;
  final SessionApi sessions;
  final SessionCrypto crypto;

  /// 附件存放處；null 時不提供附件（測試）。
  final Directory? mediaDir;

  /// Mesh 是否連線中。示範場的標記不可經 Mesh 傳給真正的隊友，連線中不能進入。
  final bool Function()? meshActive;

  /// 等待開場者同意時的查詢間隔。
  final Duration pollEvery;

  RoomTicket? _ticket;
  String? _callsign;
  String? _server;
  bool _entering = false;
  bool _demo = false;
  bool _busy = false;
  String? _errorCode;
  int _waiting = 0;
  bool _listed = false;

  /// 目前的入場資格；不在房間裡時為 null。
  RoomTicket? get ticket => _ticket;

  /// 正在示範場。
  bool get demo => _demo;
  bool get inside => _ticket != null || _demo;

  /// 上次入場用的呼號；第一次使用時帶入 TAK 設定的呼號。
  String get callsign => _callsign ?? tak.settings?.callsign ?? '';

  /// 上次開場使用的伺服器。
  String? get server => _server;
  bool get entering => _entering;

  /// 正在等待公開場次的開場者同意。
  bool get waiting => _waiting != 0;

  /// 開場者的操作正在進行。
  bool get busy => _busy;

  /// 最近一次入場或操作失敗、被中斷的原因。
  String? get errorCode => _errorCode;

  /// 場次公開在大廳。只有開場者知道，進入房間頁時以 [refreshListed] 更新。
  bool get listed => _listed;

  /// 目前的邀請；不是開場者或不知道邀請碼時為 null。
  SessionInvite? get invite => switch (_ticket) {
    RoomTicket(:final roomUrl, :final key?, :final invite?) => SessionInvite(
      server: Uri.parse(roomUrl),
      invite: invite,
      key: key,
    ),
    _ => null,
  };

  Future<void> init() async {
    _callsign = await store.loadCallsign();
    _server = await store.loadServer();
    _ticket = await store.load();
    notifyListeners();
    if (_ticket case final t?) {
      await _connect(t);
    } else {
      // 上次離開房間時沒清乾淨（例如 App 被系統結束）。
      tak.forgetRoomChat();
    }
  }

  Future<void> _connect(RoomTicket t) => tak.connectRoom(
    t.roomUrl,
    t.credential,
    key: t.key,
    media: switch (mediaDir) {
      final dir? when t.key != null => EncryptedRoomMedia(
        ticket: t,
        api: sessions,
        crypto: crypto,
        dir: dir,
      ),
      _ => null,
    },
  );

  /// 以掃到或貼上的內容入場（場地的入場碼或玩家的邀請連結）；
  /// 成功時回傳 true，失敗原因在 [errorCode]。
  Future<bool> enter(String scanned, String callsign) {
    final invite = SessionInvite.parse(scanned);
    if (invite != null) return join(invite, callsign);
    final code = EntryCode.parse(scanned);
    return _enter(callsign, (name) async {
      if (code == null) throw const RoomApiException('ROOM_NOT_A_CODE');
      return api.redeem(code, device: await store.device(), callsign: name);
    });
  }

  /// 以邀請加入玩家自行開的場次。
  Future<bool> join(SessionInvite i, String callsign) => _enter(
    callsign,
    (name) async => RoomTicket(
      roomUrl: '${i.server}',
      credential: await sessions.join(
        i,
        callsign: crypto.sealName(i.key, name),
        device: await store.deviceFor(i.server),
      ),
      session: '',
      venue: '',
      key: i.key,
    ),
  );

  /// 自行開場，成為開場者。
  Future<bool> open(Uri server, String name, String callsign) =>
      _enter(callsign, (me) async {
        final title = name.trim();
        if (title.isEmpty) throw const RoomApiException('BAD_REQUEST');
        final key = crypto.newKey();
        final (credential, invite) = await sessions.open(
          server,
          name: crypto.sealName(key, title),
          callsign: crypto.sealName(key, me),
          device: await store.deviceFor(server),
        );
        await store.saveServer('$server');
        _server = '$server';
        return RoomTicket(
          roomUrl: '$server',
          credential: credential,
          session: title,
          venue: '',
          key: key,
          invite: invite,
        );
      });

  Future<bool> _enter(
    String callsign,
    Future<RoomTicket> Function(String name) admit,
  ) async {
    if (_entering || inside) return false;
    final name = callsign.trim();
    if (name.isEmpty) {
      _errorCode = 'ROOM_NOT_A_CODE';
      notifyListeners();
      return false;
    }
    _entering = true;
    _errorCode = null;
    notifyListeners();
    try {
      final t = await admit(name);
      // 入場碼已用掉，先存好資格再連線；這時 App 被關閉也不會失去入場資格。
      await store.save(t);
      await store.saveCallsign(name);
      _callsign = name;
      _ticket = t;
      await _connect(t);
      return true;
    } on RoomApiException catch (e) {
      _errorCode = e.code;
      return false;
    } finally {
      _entering = false;
      notifyListeners();
    }
  }

  /// 以工作人員取得的主辦方資格進入房間。
  Future<void> enterAs(RoomTicket ticket) async {
    if (_entering || inside) return;
    _errorCode = null;
    await store.save(ticket);
    _ticket = ticket;
    await _connect(ticket);
    notifyListeners();
  }

  /// 進入示範場。
  Future<void> startDemo(
    String callsign,
    AppLocalizations Function() strings,
  ) async {
    if (_entering || inside) return;
    if (meshActive?.call() ?? false) {
      _errorCode = 'DEMO_MESH_ACTIVE';
      notifyListeners();
      return;
    }
    _errorCode = null;
    _demo = true;
    final name = callsign.trim();
    await tak.connectRoom(
      '',
      name.isEmpty ? 'YOU' : name,
      via: DemoSession(strings: strings),
    );
    notifyListeners();
  }

  // ---- 公開場次 ----

  /// 申請加入公開場次並等待開場者同意；同意後自動加入。
  ///
  /// 金鑰由開場者以這次申請的公鑰包好，經伺服器轉交，伺服器解不開。
  Future<bool> requestJoin(Uri server, String room, String callsign) async {
    if (_entering || inside || waiting) return false;
    final name = callsign.trim();
    if (name.isEmpty) return false;
    final attempt = _waiting = DateTime.now().microsecondsSinceEpoch;
    _errorCode = null;
    notifyListeners();
    SessionInvite? invite;
    try {
      final (secret, publicKey) = crypto.requestKeys();
      final token = await sessions.request(
        server,
        room,
        name: name,
        publicKey: publicKey,
      );
      while (invite == null && _waiting == attempt) {
        await Future<void>.delayed(pollEvery);
        if (_waiting != attempt) return false;
        try {
          final sealed = await sessions.pollRequest(server, room, token);
          if (sealed == null) continue;
          invite = SessionInvite.parse(_unwrap(secret, sealed));
          // 只接受同一個伺服器的邀請。
          if (invite == null || '${invite.server}' != '$server') {
            throw const RoomApiException('CODE_INVALID');
          }
        } on RoomApiException catch (e) {
          // 暫時斷線時繼續等。
          if (!e.code.startsWith('NET_')) rethrow;
        }
      }
    } on RoomApiException catch (e) {
      if (_waiting == attempt) _errorCode = e.code;
      invite = null;
    } finally {
      if (_waiting == attempt) _waiting = 0;
      notifyListeners();
    }
    return invite != null && await join(invite, name);
  }

  String _unwrap(String secret, String sealed) {
    try {
      return crypto.unwrap(secret, sealed);
    } on Exception {
      throw const RoomApiException('CODE_INVALID');
    }
  }

  void cancelRequest() {
    _waiting = 0;
    notifyListeners();
  }

  // ---- 開場者 ----

  /// 執行開場者的操作；失敗原因在 [errorCode]。
  Future<bool> _host(Future<void> Function(RoomTicket t) action) async {
    final t = _ticket;
    if (t == null || t.key == null || _busy) return false;
    _busy = true;
    _errorCode = null;
    notifyListeners();
    try {
      await action(t);
      return true;
    } on RoomApiException catch (e) {
      _errorCode = e.code;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _saveInvite(RoomTicket t, String invite) async {
    // 操作期間可能已被移出房間。
    if (_ticket?.credential != t.credential) return;
    final next = t.withInvite(invite);
    _ticket = next;
    await store.save(next);
  }

  /// `standby` 或 `active`。
  Future<bool> setState(String state) =>
      _host((t) async => _listed = await sessions.update(t, state: state));

  /// 查詢場次目前是否公開（例如剛接手成為開場者）。
  Future<void> refreshListed() async {
    final t = _ticket;
    if (t?.key == null) return;
    try {
      _listed = await sessions.update(t!);
      notifyListeners();
    } on RoomApiException {
      // 離線時維持原狀。
    }
  }

  /// 結束場次；所有人中斷連線，不能再開始。
  Future<bool> end() => _host((t) => sessions.update(t, state: 'ended'));

  Future<bool> unlist() =>
      _host((t) async => _listed = await sessions.update(t, listed: false));

  /// 取得公開到大廳用的一次性代碼，交給 [publish] 送到大廳服務。
  Future<bool> list(Future<void> Function(String code) publish) =>
      _host((t) async {
        await publish(await sessions.listingCode(t));
        _listed = true;
      });

  Future<bool> renewInvite() =>
      _host((t) async => _saveInvite(t, await sessions.rotateInvite(t)));

  Future<bool> kick(String member) =>
      _host((t) async => _saveInvite(t, await sessions.kick(t, member)));

  Future<bool> handOver(String member) =>
      _host((t) => sessions.handOver(t, member));

  /// 同意或拒絕加入申請。
  Future<bool> answer(JoinRequestDto r, {required bool accept}) =>
      _host((t) async {
        if (!accept) return sessions.answer(t, r.id);
        if (t.invite == null) {
          await _saveInvite(t, await sessions.rotateInvite(t));
        }
        final link = invite?.link;
        if (link == null) return;
        final String sealed;
        try {
          sealed = crypto.wrap(r.publicKey, link);
        } on Exception {
          throw const RoomApiException('BAD_REQUEST');
        }
        await sessions.answer(t, r.id, sealed: sealed);
      });

  // ---- 離開 ----

  /// 離開房間並丟棄入場資格。自助場次會讓出名額；開場者離開時由最早加入的人接手。
  Future<void> leave() async {
    _errorCode = null;
    final t = _ticket;
    await _drop();
    if (t?.key != null) {
      try {
        await sessions.leave(t!);
      } on RoomApiException {
        // 離線也能離開；名額會在場次結束時釋出。
      }
    }
  }

  void _onClosed(String code) {
    _errorCode = code;
    unawaited(_drop());
  }

  Future<void> _drop() async {
    _ticket = null;
    _demo = false;
    _listed = false;
    await tak.disconnect();
    await store.clear();
    tak.forgetRoomChat();
    notifyListeners();
  }
}
