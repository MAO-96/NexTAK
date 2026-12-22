import 'dart:async';

import 'package:flutter/foundation.dart';

import '../tak/tak_controller.dart';
import 'room_store.dart';
import 'venue_api.dart';

/// 掃碼入場、重開 App 自動回到房間、離開房間。房間內的收發由 [TakController] 處理。
class RoomController extends ChangeNotifier {
  RoomController({required this.tak, required this.api, required this.store}) {
    tak.onRoomClosed = _onClosed;
  }

  final TakController tak;
  final VenueApi api;
  final RoomStore store;

  RoomTicket? _ticket;
  String? _callsign;
  bool _entering = false;
  String? _errorCode;

  /// 目前的入場資格；不在房間裡時為 null。
  RoomTicket? get ticket => _ticket;

  /// 上次入場用的呼號；第一次使用時帶入 TAK 設定的呼號。
  String get callsign => _callsign ?? tak.settings?.callsign ?? '';
  bool get entering => _entering;

  /// 最近一次入場失敗或被中斷的原因。
  String? get errorCode => _errorCode;

  Future<void> init() async {
    _callsign = await store.loadCallsign();
    _ticket = await store.load();
    notifyListeners();
    if (_ticket case final t?) {
      await tak.connectRoom(t.roomUrl, t.credential);
    }
  }

  /// 以掃到的內容入場；成功時回傳 true，失敗原因在 [errorCode]。
  Future<bool> enter(String scanned, String callsign) async {
    if (_entering || _ticket != null) return false;
    final name = callsign.trim();
    final code = EntryCode.parse(scanned);
    if (code == null || name.isEmpty) {
      _errorCode = 'ROOM_NOT_A_CODE';
      notifyListeners();
      return false;
    }
    _entering = true;
    _errorCode = null;
    notifyListeners();
    try {
      final t = await api.redeem(
        code,
        device: await store.device(),
        callsign: name,
      );
      // 入場碼已用掉，先存好資格再連線；這時 App 被關閉也不會失去入場資格。
      await store.save(t);
      await store.saveCallsign(name);
      _callsign = name;
      _ticket = t;
      await tak.connectRoom(t.roomUrl, t.credential);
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
    if (_entering || _ticket != null) return;
    _errorCode = null;
    await store.save(ticket);
    _ticket = ticket;
    await tak.connectRoom(ticket.roomUrl, ticket.credential);
    notifyListeners();
  }

  /// 離開房間並丟棄入場資格。
  Future<void> leave() async {
    _errorCode = null;
    await _drop();
  }

  void _onClosed(String code) {
    _errorCode = code;
    unawaited(_drop());
  }

  Future<void> _drop() async {
    _ticket = null;
    await tak.disconnect();
    await store.clear();
    notifyListeners();
  }
}
