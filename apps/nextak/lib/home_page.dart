import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'casualty/casualty_controller.dart';
import 'casualty/casualty_labels.dart';
import 'casualty/casualty_page.dart';
import 'chat/chat_hub.dart';
import 'chat/chat_tools.dart';
import 'core/core_bridge.dart';
import 'emergency/emergency_controller.dart';
import 'map/map_errors.dart';
import 'map/share_inbox.dart';
import 'emergency/emergency_page.dart';
import 'exercise/exercise_controller.dart';
import 'exercise/exercise_page.dart';
import 'l10n/app_localizations.dart';
import 'l10n/locale.dart';
import 'map/basemap_sheet.dart';
import 'map/map_services.dart';
import 'map/nextak_map.dart';
import 'map/offline/offline_page.dart';
import 'markers/data_package_page.dart';
import 'markers/marker_controller.dart';
import 'markers/photo_source.dart';
import 'markers/photo_view.dart';
import 'markers/marker_editor.dart';
import 'mesh/mesh_controller.dart';
import 'mesh/mesh_page.dart';
import 'nav/nav_controller.dart';
import 'nav/nav_page.dart';
import 'nav/nav_panel.dart';
import 'nav/nav_text.dart';
import 'nav/route_bridge.dart';
import 'nav/routing_data.dart';
import 'settings/settings_page.dart';
import 'settings/wipe.dart';
import 'tracks/track_controller.dart';
import 'tracks/tracks_page.dart';
import 'map/coords.dart';
import 'map/measure.dart';
import 'terrain/hlz_sheet.dart';
import 'nav/heading.dart';
import 'nav/nav_pointer.dart';
import 'geofence/geofence_controller.dart';
import 'geofence/geofence_page.dart';
import 'map/map_follow.dart';
import 'map/offline/area_selector.dart';
import 'map/offline/download_sheet.dart';
import 'map/range_ring_dialog.dart';
import 'map/range_rings.dart';
import 'map/scale_bar.dart';
import 'map/unit_symbols.dart';
import 'routes/route_plan_controller.dart';
import 'routes/routes_page.dart';
import 'terrain/line_of_sight_page.dart';
import 'terrain/terrain_dialogs.dart';
import 'terrain/terrain_service.dart';
import 'aar/aar_page.dart';
import 'aar/aar_recorder.dart';
import 'rollcall/roll_call.dart';
import 'rollcall/roll_call_page.dart';
import 'ui/night_mode.dart';
import 'search/search.dart';
import 'shapes/shape_controller.dart';
import 'shapes/shape_page.dart';
import 'ui/unit_age.dart';
import 'ui/display_settings.dart';
import 'status/quick_status.dart';
import 'status/quick_status_sheet.dart';
import 'lobby/lobby_controller.dart';
import 'lobby/lobby_page.dart';
import 'room/device_status.dart';
import 'room/room_controller.dart';
import 'room/room_page.dart';
import 'room/session_api.dart' show SessionInvite;
import 'tak/location_source.dart';
import 'tak/chat_page.dart';
import 'team/roster_page.dart';
import 'tak/tak_controller.dart';
import 'tak/tak_server_page.dart';
import 'tak/team.dart';
import 'ui/hud.dart';
import 'ui/radial_menu.dart';
import 'ui/side_panel.dart';
import 'ui/toolbar.dart';
import 'ui/theme.dart';
import 'update/update_controller.dart' show UpdateController;
import 'update/update_page.dart';

/// 主畫面（ADR-026）：整面地圖，上方狀態列（呼號、隊伍色、連線狀態），右下地圖按鈕
/// （圖層、定位），底部操作列（連線、聊天、標記、導航、更多）。長按地圖叫出就地動作。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.core,
    required this.maps,
    required this.locale,
    this.markers,
    this.tak,
    this.room,
    this.lobby,
    this.device = const NoDeviceStatus(),
    this.chatPhotos,
    this.voiceRecorder,
    this.voicePlayer,
    this.mesh,
    this.nav,
    this.routingData,
    this.updates,
    this.exercise,
    this.emergency,
    this.location,
    this.shareInbox,
    this.wiper,
    this.heading = const DeviceHeadingSource(),
    this.displaySettings,
    this.coords,
    this.tracks,
    this.geofences,
    this.workDir,
    this.photos,
    this.casualties,
    this.shapes,
    this.rangeRings,
    this.routePlans,
    this.aar,
    this.terrain,
  });

  final CoreBridge core;
  final MapServices maps;
  final LocaleController locale;

  /// 自己放的標記；null 時不能放標記（測試用）。
  final MarkerController? markers;

  /// TAK Server 連線；null 時不顯示 TAK 功能（測試用）。
  final TakController? tak;
  final RoomController? room;
  final LobbyController? lobby;

  /// 加入場次前的手機狀態檢查與分享。
  final DeviceStatus device;

  /// 聊天的照片與語音；null 時不顯示。
  final ChatPhotos? chatPhotos;
  final VoiceRecorder? voiceRecorder;
  final VoicePlayer? voicePlayer;

  /// Meshtastic 電台；null 時不顯示 Mesh 功能（測試用）。
  final MeshController? mesh;

  /// 導航；null 時不顯示導航功能（測試用）。
  final NavController? nav;
  final RoutingDataController? routingData;

  /// App 內更新；null 時不顯示（測試用）。
  final UpdateController? updates;

  /// 演練「倒地與救援」；null 時不顯示（測試用）。
  final ExerciseController? exercise;

  /// 緊急求救；null 時不顯示（測試用）。
  final EmergencyController? emergency;

  /// 自己的位置（沒有任何連線時也顯示在地圖上、供「定位」使用）；null 時不取得定位（測試用）。
  final LocationSource? location;

  /// 從其他 App 分享進來的地圖來源；null 時不接收（測試用）。
  final ShareInbox? shareInbox;

  /// 清除本機資料（設定頁）；null 時不顯示。
  final DataWiper? wiper;

  /// 手機朝向，給導航方向箭頭；測試時替換。
  final HeadingSource heading;

  /// 過期單位保留時間；null 時設定頁不顯示。
  final DisplaySettings? displaySettings;

  /// 座標格式與前往座標（ROADMAP 1.9）；null 時不顯示準星座標。
  final CoordBridge? coords;

  /// 移動軌跡（ROADMAP 1.7）；null 時不記錄、不顯示。
  final TrackController? tracks;

  /// 電子圍籬（ROADMAP 1.11）；null 時不顯示。
  final GeofenceController? geofences;

  /// 暫存檔資料夾（打包資料包）；null 時不顯示資料包（測試用）。
  final Directory? workDir;

  /// 相機與相簿（拍照標記）；null 時不顯示（測試用）。
  final PhotoSource? photos;

  /// 傷患回報；null 時不顯示（測試用）。
  final CasualtyController? casualties;

  /// 繪圖（ROADMAP 1.14）；null 時不顯示（測試用）。
  final ShapeController? shapes;

  /// 範圍環與靶心（ROADMAP 1.15）；null 時不顯示（測試用）。
  final RangeRingController? rangeRings;

  /// 規劃路線（ROADMAP 1.18）；null 時不顯示（測試用）。
  final RoutePlanController? routePlans;

  /// 行動後檢討記錄（ROADMAP 1.21）；null 時不記錄（測試用）。
  final AarRecorder? aar;

  /// 通視分析（ROADMAP 1.24）；null 時不顯示（測試用）。
  final TerrainService? terrain;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  NexTakMapController? _map;
  ChatHub? _chat;

  /// 每個人最新的狀態回報（ROADMAP 1.39）。
  QuickStatusTracker? _statusTracker;

  /// 沒送出的檢查點回報（ROADMAP 1.22），連線恢復時補送。
  final List<String> _pendingCpReports = [];
  void _flushCpReports() {
    final chat = _chat;
    if (_pendingCpReports.isEmpty || chat == null || !chat.active) return;
    final list = [..._pendingCpReports];
    _pendingCpReports.clear();
    for (final text in list) {
      if (!chat.sendChat(text)) _pendingCpReports.add(text);
    }
  }

  /// 到達跟隨中路線的檢查點：送到所有聊天室並提示（ROADMAP 1.22）。
  void _checkCheckpoint(double lat, double lon) {
    final hit = widget.routePlans?.onPosition(lat, lon);
    if (hit == null || !mounted) return;
    final name = hit.route.name;
    final text = hit.end
        ? '$name: END reached'
        : '$name: CP${hit.index} reached';
    final report = widget.routePlans?.reportCheckpoints ?? true;
    var sent = false;
    if (report) {
      sent = _chat?.sendChat(text) ?? false;
      // 沒有連線時排隊，連上後補送。
      if (!sent) _pendingCpReports.add(text);
    }
    final t = AppLocalizations.of(context);
    unawaited(HapticFeedback.vibrate());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hit.end
              ? t.routePlanEndReached(name, sent ? t.routePlanReported : '')
              : t.routePlanCheckpointReached(
                  hit.index,
                  name,
                  sent ? t.routePlanReported : '',
                ),
        ),
      ),
    );
  }

  /// 已提示過的加入申請。
  final Set<String> _seenRequests = {};

  /// 有人申請加入自己開的公開場次：不論在哪一頁都提示，點選到房間頁處理。
  void _checkJoinRequests() {
    if (widget.room == null || !mounted) return;
    for (final r in widget.tak!.joinRequests) {
      if (!_seenRequests.add(r.id)) continue;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.alertJoinRequest(r.name)),
          action: SnackBarAction(
            label: t.room,
            onPressed: () {
              if (!mounted) return;
              Navigator.of(context).popUntil((r) => r.isFirst);
              _openRoom();
            },
          ),
        ),
      );
    }
  }

  /// 記錄中時把聊天寫進行動後檢討記錄（ROADMAP 1.21）。
  void _recordChat() {
    final aar = widget.aar;
    final chat = _chat;
    if (aar == null || chat == null || !aar.recording) return;
    final msgs = chat.messages;
    // 只看最後幾則：新訊息都在尾端，記錄器會去重。
    for (final m in msgs.skip(math.max(0, msgs.length - 20))) {
      // 私訊、群組與本機產生的提示不記錄。
      if (m.toUid != null || m.groupId != null || m.senderUid.isEmpty) continue;
      aar.chat(
        m.messageId,
        m.senderUid,
        m.senderCallsign,
        m.text,
        m.timestampMs,
      );
    }
  }

  /// 隊友緊急警報開始與取消（ROADMAP 1.21）。
  final Map<String, EmergencyAlertDto> _aarAlerts = {};
  String? _aarRecordingId;
  void _recordEmergency() {
    final aar = widget.aar;
    final e = widget.emergency;
    if (aar == null || e == null || !aar.recording) {
      _aarAlerts.clear();
      _aarRecordingId = null;
      return;
    }
    // 新的記錄：開始當下已在發出的警報也要記一筆開始。
    if (aar.activeId != _aarRecordingId) {
      _aarRecordingId = aar.activeId;
      _aarAlerts.clear();
    }
    final now = {for (final a in e.incoming) a.uid: a};
    for (final a in now.values) {
      final prev = _aarAlerts[a.uid];
      if (prev == null || prev.kind != a.kind) {
        aar.emergency(
          a.authorUid,
          a.callsign,
          a.kind.name,
          lat: EmergencyController.hasPosition(a) ? a.lat : null,
          lon: EmergencyController.hasPosition(a) ? a.lon : null,
        );
      }
    }
    for (final a in _aarAlerts.values) {
      if (!now.containsKey(a.uid)) {
        aar.emergency(a.authorUid, a.callsign, a.kind.name, cancelled: true);
      }
    }
    _aarAlerts
      ..clear()
      ..addAll(now);
  }

  /// 已提示過的點名 id（ROADMAP 1.20）。
  String? _seenRollCall;

  /// 隊友發起新的點名時提示，可直接回覆 OK。
  void _checkRollCall() {
    final chat = _chat;
    if (chat == null || !mounted) return;
    final rc = currentRollCall(chat.messages);
    if (rc == null || rc.id == _seenRollCall) return;
    _seenRollCall = rc.id;
    // 連線後才補收到的舊點名不提示。
    final age = DateTime.now().millisecondsSinceEpoch - rc.timestampMs;
    if (age > rollCallUntaggedWindow.inMilliseconds) return;
    if (rc.isMine(chat.uid) || rc.replies.containsKey(chat.uid)) return;
    final t = AppLocalizations.of(context);
    unawaited(HapticFeedback.vibrate());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 20),
        content: Text(t.rollCallIncoming(rc.callerCallsign)),
        action: SnackBarAction(
          label: t.rollCallReplyOk,
          onPressed: () => replyRollCall(chat, rc.id, RollCallStatus.ok),
        ),
      ),
    );
  }

  /// 本機定位（不依賴任何連線）。
  LocationFix? _ownFix;
  StreamSubscription<LocationFix>? _fixSub;

  /// 第一次取得定位時把地圖移到自己的位置。
  bool _centered = false;

  Timer? _fadeTimer;
  AppLifecycleListener? _lifecycle;

  /// 軌跡變動時最多每 3 秒重畫一次路線（軌跡點多，不必每點重畫）。
  Timer? _tracksTimer;

  void _onTracks() {
    _tracksTimer ??= Timer(const Duration(seconds: 3), () {
      _tracksTimer = null;
      if (mounted) _syncRoutes();
    });
  }

  @override
  void initState() {
    super.initState();
    widget.tak?.addListener(_syncUnits);
    widget.mesh?.addListener(_syncUnits);
    widget.nav?.addListener(_onNav);
    widget.markers?.addListener(_syncUnits);
    widget.exercise?.addListener(_syncUnits);
    widget.emergency?.addListener(_syncUnits);
    widget.displaySettings?.addListener(_syncUnits);
    widget.tracks?.addListener(_onTracks);
    _measure.addListener(_onMeasure);
    widget.geofences?.addListener(_syncRoutes);
    widget.shapes?.addListener(_syncRoutes);
    widget.rangeRings?.addListener(_syncRoutes);
    widget.routePlans?.addListener(_syncRoutes);
    _lifecycle = AppLifecycleListener(
      // 背景時不開指南針（省電）；回到前景再接上。
      onShow: () {
        if (_follow == FollowMode.heading) _startHeading();
      },
      onHide: () {
        _stopHeading();
        unawaited(widget.tracks?.flush());
      },
      onDetach: () => unawaited(widget.tracks?.flush()),
    );
    // 久未更新的隊友逐步淡化（ROADMAP 1.8）：沒有新事件時也定期重畫。
    _fadeTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      widget.tracks?.tick();
      if ((widget.tak?.units.isNotEmpty ?? false) ||
          (widget.mesh?.units.isNotEmpty ?? false)) {
        _syncUnits();
      }
    });
    final hubs = <ChatHub>[?widget.tak, ?widget.mesh];
    _chat = switch (hubs.length) {
      0 => null,
      1 => hubs.single,
      _ => CombinedChat(hubs),
    };
    if (_chat case final chat?) _statusTracker = QuickStatusTracker(chat);
    widget.tak?.addListener(_checkJoinRequests);
    _chat?.addListener(_checkRollCall);
    _chat?.addListener(_recordChat);
    _chat?.addListener(_flushCpReports);
    widget.emergency?.addListener(_recordEmergency);
    widget.aar?.addListener(_recordEmergency);
    // 開啟 App 前的點名不再提示。
    _seenRollCall = currentRollCall(_chat?.messages ?? const [])?.id;
    if (widget.updates != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
    }
    unawaited(_startLocation());
    unawaited(_startShareInbox());
  }

  StreamSubscription<SharedItem>? _shareSub;

  /// 分享或開啟到 NexTAK 的地圖來源：匯入並切換到新底圖。
  Future<void> _startShareInbox() async {
    final inbox = widget.shareInbox;
    if (inbox == null) return;
    _shareSub = inbox.items.listen((i) => unawaited(_queueShared(i)));
    final first = await inbox.take();
    if (first != null) await _queueShared(first);
  }

  /// 一次匯入一個分享，連續分享多個檔案時依序處理。
  Future<void> _shareQueue = Future.value();

  Future<void> _queueShared(SharedItem item) {
    final next = _shareQueue.then((_) => _importShared(item));
    _shareQueue = next.catchError((_) {});
    return next;
  }

  Future<void> _importShared(SharedItem item) async {
    if (widget.room != null) {
      if (SessionInvite.parse(item.text ?? '') case final invite?) {
        // 蓋在上面的頁面先收起，避免疊出兩個房間頁。
        Navigator.of(context).popUntil((r) => r.isFirst);
        _openRoom(invite: invite);
        return;
      }
    }
    final store = widget.maps.store;
    String text;
    try {
      final added = await importShared(store, item);
      if (added.isNotEmpty) await store.select(added.first.id);
      if (!mounted) return;
      text = AppLocalizations.of(context).importDone(added.length);
    } catch (e) {
      if (!mounted) return;
      text = mapErrorMessage(AppLocalizations.of(context), e);
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _startLocation() async {
    final loc = widget.location;
    if (loc == null) return;
    if (await loc.ensureAccess() != LocationAccess.granted || !mounted) return;
    _fixSub = loc.fixes().listen((f) {
      _ownFix = f;
      _ownFixChanged.value++;
      widget.emergency?.notePosition(f.lat, f.lon);
      if (!_centered && _map != null) {
        _centered = true;
        unawaited(_map!.moveTo(f.lat, f.lon, zoom: 15));
      }
      _syncUnits();
    });
  }

  /// 本機定位更新時通知（方向箭頭等不靠整頁重畫的元件用）。
  final _ownFixChanged = ValueNotifier<int>(0);

  /// 目前最新的自己位置：連線中的來源優先，再來是本機定位。
  LocationFix? get _fix {
    final tak = widget.tak;
    final mesh = widget.mesh;
    return (tak?.active == true ? tak?.fix : null) ??
        (mesh?.active == true ? mesh?.fix : null) ??
        widget.nav?.fix ??
        _ownFix;
  }

  /// 準星（畫面中心）位置，顯示座標用。
  (double, double)? _center;

  Future<void> _updateCenter() async {
    final c = await _map?.center();
    if (c != null && mounted && c != _center) {
      setState(() => _center = c);
      if (_measure.from != null || _fenceDraft != null || _shapeDraft != null) {
        _syncRoutes();
      }
    }
  }

  /// 距離方位線與追蹤線（ROADMAP 1.10）。
  final _measure = MeasureController();

  void _onMeasure() {
    if (!mounted) return;
    setState(() {});
    _syncRoutes();
  }

  /// 追蹤目標目前位置（隊友或標記）；目標消失時為 null。
  (double, double)? _houndTarget() {
    final uid = _measure.houndUid;
    if (uid == null) return null;
    final u = _mergedUnits()[uid];
    return u == null ? null : (u.lat, u.lon);
  }

  String _rbText(AppLocalizations t, double m, double bearing) => t.measureInfo(
    formatDistance(m),
    formatBearing(bearing),
    _etaText(walkingEta(m)),
  );

  String _etaText(Duration d) => d.inHours >= 1
      ? '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')} h'
      : '${d.inMinutes.clamp(1, 59)} min';

  Widget? _measurePanel(AppLocalizations t) {
    final from = _measure.from;
    final center = _center;
    String? text;
    final actions = <Widget>[];
    if (from != null && center != null) {
      final m = distanceMeters(from.$1, from.$2, center.$1, center.$2);
      text = _rbText(
        t,
        m,
        bearingDegrees(from.$1, from.$2, center.$1, center.$2),
      );
      actions.addAll([
        TextButton(
          key: const Key('measure-pin'),
          onPressed: () => _measure.pin(center),
          child: Text(t.measurePin),
        ),
        TextButton(
          key: const Key('measure-cancel'),
          onPressed: _measure.cancelMeasure,
          child: Text(t.cancel),
        ),
      ]);
    } else if (_measure.houndUid != null) {
      final target = _houndTarget();
      final fix = _fix;
      if (target == null) {
        text = t.houndLost(_measure.houndName);
      } else if (fix == null) {
        text = t.houndNoFix(_measure.houndName);
      } else {
        final m = distanceMeters(fix.lat, fix.lon, target.$1, target.$2);
        text =
            '${_measure.houndName}：${_rbText(t, m, bearingDegrees(fix.lat, fix.lon, target.$1, target.$2))}';
      }
      actions.add(
        TextButton(
          key: const Key('hound-stop'),
          onPressed: _measure.stopHound,
          child: Text(t.houndStop),
        ),
      );
    }
    if (text == null) return null;
    return Material(
      key: const Key('measure-panel'),
      color: NexTakColors.hud,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexTakRadius.m),
        side: const BorderSide(color: NexTakColors.hudBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Expanded(child: Text(text)),
            ...actions,
          ],
        ),
      ),
    );
  }

  /// 畫多邊形圍籬時已加入的頂點；null 表示沒有在畫。
  List<(double, double)>? _fenceDraft;

  Widget? _fencePanel(AppLocalizations t) {
    final draft = _fenceDraft;
    if (draft == null) return null;
    return Material(
      key: const Key('fence-panel'),
      color: NexTakColors.hud,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexTakRadius.m),
        side: const BorderSide(color: NexTakColors.hudBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Expanded(child: Text(t.fenceDraft(draft.length))),
            TextButton(
              key: const Key('fence-add-point'),
              onPressed: () {
                final c = _center;
                if (c == null || _nearLast(draft, c)) return;
                setState(() => _fenceDraft = [...draft, c]);
                _syncRoutes();
              },
              child: Text(t.fenceAddPoint),
            ),
            TextButton(
              key: const Key('fence-finish'),
              onPressed: isValidPolygon(_withCenter(draft))
                  ? () => unawaited(_finishFence(_withCenter(draft)))
                  : null,
              child: Text(t.fenceFinish),
            ),
            TextButton(
              onPressed: () {
                setState(() => _fenceDraft = null);
                _syncRoutes();
              },
              child: Text(t.cancel),
            ),
          ],
        ),
      ),
    );
  }

  /// 正在畫的圖形；null 表示沒有在畫。矩形、圓形只有第一點，第二點是準星。
  ({ShapeKindDto kind, List<(double, double)> points})? _shapeDraft;

  /// 草稿是規劃路線（ROADMAP 1.18）而不是圖形；畫法同折線。
  bool _draftIsRoute = false;

  /// 草稿加上準星後的頂點（矩形為四角；圓形為圓心與準星）。
  List<(double, double)> _shapeDraftPoints() {
    final d = _shapeDraft;
    if (d == null) return const [];
    final c = _center;
    return switch (d.kind) {
      ShapeKindDto.rectangle =>
        c == null || _nearLast(d.points, c)
            ? d.points
            : widget.shapes!.geometry.rectangle(d.points.first, c),
      ShapeKindDto.circle => d.points,
      _ => _withCenter(d.points),
    };
  }

  /// 草稿的圓半徑（公尺）：圓心到準星。
  double _shapeDraftRadius() {
    final d = _shapeDraft;
    final c = _center;
    if (d == null || c == null || d.kind != ShapeKindDto.circle) return 0;
    return widget.shapes!.geometry.distanceM(d.points.first, c);
  }

  bool _shapeDraftReady() {
    final d = _shapeDraft;
    if (d == null) return false;
    return switch (d.kind) {
      ShapeKindDto.polyline => _shapeDraftPoints().length >= 2,
      ShapeKindDto.polygon => isValidPolygon(_shapeDraftPoints()),
      ShapeKindDto.rectangle => _shapeDraftPoints().length == 4,
      ShapeKindDto.circle => _shapeDraftRadius() >= 1,
    };
  }

  Widget? _shapePanel(AppLocalizations t) {
    final d = _shapeDraft;
    if (d == null) return null;
    final kind = shapeKindLabel(t, d.kind);
    final multi =
        d.kind == ShapeKindDto.polyline || d.kind == ShapeKindDto.polygon;
    // 草稿即時量測（ROADMAP 1.28）：長度、面積與周長，含準星所在的下一點。
    final measure = shapeMeasure(
      d.kind,
      _shapeDraftPoints(),
      d.kind == ShapeKindDto.circle ? _shapeDraftRadius() : 0,
    );
    return Material(
      key: const Key('shape-panel'),
      color: NexTakColors.hud,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexTakRadius.m),
        side: const BorderSide(color: NexTakColors.hudBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                [
                  _draftIsRoute
                      ? t.routePlanDraft(d.points.length)
                      : multi
                      ? t.shapeDraftPoints(kind, d.points.length)
                      : t.shapeDraftSize(kind),
                  ?measure,
                ].join('\n'),
                key: const Key('shape-panel-text'),
              ),
            ),
            if (multi)
              TextButton(
                key: const Key('shape-add-point'),
                onPressed: () {
                  final c = _center;
                  if (c == null || _nearLast(d.points, c)) return;
                  setState(
                    () =>
                        _shapeDraft = (kind: d.kind, points: [...d.points, c]),
                  );
                  _syncRoutes();
                },
                child: Text(t.shapeAddPoint),
              ),
            TextButton(
              key: const Key('shape-finish'),
              onPressed: _shapeDraftReady()
                  ? () => unawaited(_finishShape())
                  : null,
              child: Text(t.shapeFinish),
            ),
            TextButton(
              onPressed: () {
                setState(() => _shapeDraft = null);
                _syncRoutes();
              },
              child: Text(t.cancel),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _finishShape() async {
    final d = _shapeDraft;
    final sc = widget.shapes;
    if (d == null) return;
    final points = _shapeDraftPoints();
    final radius = _shapeDraftRadius();
    final isRoute = _draftIsRoute;
    setState(() => _shapeDraft = null);
    _syncRoutes();
    final t = AppLocalizations.of(context);
    if (isRoute) {
      await _saveRoutePlan(points);
      return;
    }
    if (sc == null) return;
    final kind = shapeKindLabel(t, d.kind);
    final e = await ShapeEditDialog.show(
      context,
      title: t.shapeNew,
      kind: d.kind,
      name: t.shapeDefaultName(kind, sc.own.length + 1),
      fill: d.kind != ShapeKindDto.polyline,
    );
    if (e == null) return;
    final s = await sc.add(
      kind: d.kind,
      points: points,
      radiusM: radius,
      name: e.name,
      strokeArgb: e.strokeArgb,
      fill: e.fill,
      remarks: e.remarks,
    );
    if (!mounted) return;
    final shared =
        (widget.tak?.active ?? false) || (widget.mesh?.active ?? false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s == null
              ? t.shapeInvalid
              : (shared ? t.markerShared : t.markerLocalOnly),
        ),
      ),
    );
  }

  /// 兩點相距 3 公尺內視為同一點。
  static bool _nearLast(List<(double, double)> pts, (double, double) p) =>
      pts.isNotEmpty &&
      distanceMeters(pts.last.$1, pts.last.$2, p.$1, p.$2) < 3;

  /// 預覽畫到準星，完成時也把準星點算進去。
  List<(double, double)> _withCenter(List<(double, double)> draft) {
    final c = _center;
    return c == null || _nearLast(draft, c) ? draft : [...draft, c];
  }

  Future<void> _finishFence(List<(double, double)> points) async {
    setState(() => _fenceDraft = null);
    _syncRoutes();
    await _createFence(points, null);
  }

  Future<void> _createFence(
    List<(double, double)> points,
    double? radiusM,
  ) async {
    final gf = widget.geofences;
    if (gf == null) return;
    final t = AppLocalizations.of(context);
    final g = await FenceEditDialog.show(
      context,
      Geofence(
        id: gf.newId(),
        name: t.geofenceDefaultName(gf.fences.length + 1),
        points: points,
        radiusM: radiusM,
      ),
    );
    if (g != null) await gf.put(g);
  }

  /// 檢查自己與隊友是否進出圍籬；觸發時震動、提示，必要時通知隊友。
  void _checkFences((double, double)? self, Map<String, TakUnit> units) {
    final gf = widget.geofences;
    if (gf == null || gf.fences.isEmpty) return;
    final events = gf.evaluate([
      if (self != null)
        (
          uid: GeofenceController.selfUid,
          name: widget.tak?.callsign ?? '',
          lat: self.$1,
          lon: self.$2,
        ),
      for (final u in units.values)
        if (u.isContact) (uid: u.uid, name: u.callsign, lat: u.lat, lon: u.lon),
    ]);
    if (events.isEmpty || !mounted) return;
    final t = AppLocalizations.of(context);
    unawaited(HapticFeedback.vibrate());
    for (final e in events) {
      final who = e.uid == GeofenceController.selfUid ? t.fenceYou : e.name;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.entered
                ? t.fenceEntered(who, e.fence.name)
                : t.fenceExited(who, e.fence.name),
          ),
        ),
      );
      if (e.fence.notifyTeam && e.uid == GeofenceController.selfUid) {
        unawaited(
          widget.emergency?.sendGeofenceAlert(
            fenceId: e.fence.id,
            lat: e.lat,
            lon: e.lon,
          ),
        );
      }
    }
  }

  void _onRouteTap(String id) {
    // 暴露紅線蓋在規劃路線上：點紅線等於點那條路線。
    if (id.startsWith('__exposure:')) {
      if (widget.routePlans?.byUid(_exposureRouteUid ?? '') case final plan?) {
        unawaited(_showRoutePlan(plan));
      }
      return;
    }
    if (id.startsWith('shape:')) {
      _showShape(id.substring(6));
      return;
    }
    if (widget.routePlans?.byLineId(id) case final plan?) {
      unawaited(_showRoutePlan(plan));
      return;
    }
    if (widget.rangeRings?.byLineId(id) case final ring?) {
      _showRing(ring);
      return;
    }
    final line = _measure.pinnedById(id);
    if (line == null) {
      _showTeamRoute(id);
      return;
    }
    unawaited(_showPinnedLine(line));
  }

  /// 量測線：距離方位，可看高程剖面與高差（ROADMAP 1.28）或移除。
  Future<void> _showPinnedLine(RbLine line) async {
    final t = AppLocalizations.of(context);
    final terrain = widget.terrain;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.straighten),
              title: Text(_rbText(t, line.distanceM, line.bearing)),
            ),
            if (terrain != null)
              ListTile(
                key: const Key('measure-profile'),
                leading: const Icon(Icons.terrain_outlined),
                title: Text(t.measureProfile),
                onTap: () => Navigator.pop(c, 'profile'),
              ),
            ListTile(
              key: const Key('measure-remove'),
              leading: const Icon(Icons.delete_outline),
              title: Text(t.measureRemove),
              onTap: () => Navigator.pop(c, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'remove':
        _measure.removePinned(line.id);
      case 'profile' when terrain != null:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => LineOfSightPage(
              service: terrain,
              from: line.from,
              to: line.to,
              fromIsSelf: false,
            ),
          ),
        );
    }
  }

  /// 規劃完成：命名、選交通方式後存檔（ROADMAP 1.18）。
  Future<void> _saveRoutePlan(List<(double, double)> points) async {
    final rp = widget.routePlans;
    if (rp == null || points.length < 2 || !mounted) return;
    final t = AppLocalizations.of(context);
    final e = await RoutePlanDialog.show(
      context,
      title: t.routePlanNew,
      name: t.routePlanDefaultName(rp.routes.length + 1),
    );
    if (e == null) return;
    await rp.add(
      name: e.name,
      mode: e.mode,
      points: [
        for (final (lat, lon) in points) GeoPointDto(lat: lat, lon: lon),
      ],
    );
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.routePlanSaved)));
    }
  }

  bool get _canShareRoutes =>
      (widget.tak?.active ?? false) || (widget.mesh?.active ?? false);

  Future<void> _showRoutePlan(PlannedRoute r) async {
    final a = await showRoutePlanActions(
      context,
      r,
      canShare: _canShareRoutes,
      canNavigate: widget.nav != null,
      following: widget.routePlans?.followingUid == r.uid,
    );
    if (a != null) await _routePlanAction(r, a);
  }

  Future<void> _routePlanAction(PlannedRoute r, RoutePlanAction a) async {
    final rp = widget.routePlans;
    if (rp == null || !mounted) return;
    final t = AppLocalizations.of(context);
    switch (a) {
      case RoutePlanAction.show:
        final p = r.points.first;
        await _showOnMap(p.lat, p.lon, zoom: 14);
      case RoutePlanAction.share:
        final n = await rp.share(r.uid);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                n > 0 ? t.routePlanSharedToast(n) : t.routePlanShareOffline,
              ),
            ),
          );
        }
      case RoutePlanAction.navigate:
        await widget.nav?.planTo(r.points.last, mode: r.mode);
      case RoutePlanAction.follow:
        rp.follow(rp.followingUid == r.uid ? null : r.uid);
        // 開始跟隨時先用目前位置檢查一次。
        if (_fix case final f?) _checkCheckpoint(f.lat, f.lon);
      case RoutePlanAction.edit:
        final e = await RoutePlanDialog.show(
          context,
          title: t.edit,
          name: r.name,
          mode: r.mode,
        );
        if (e != null) await rp.update(r.uid, name: e.name, mode: e.mode);
      case RoutePlanAction.delete:
        await rp.remove(r.uid);
    }
  }

  void _showRing(RangeRing r) {
    final rr = widget.rangeRings;
    if (rr == null) return;
    final t = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          t.rangeRingInfo(
            formatDistance(r.spacingM),
            r.count,
            formatDistance(r.outerM),
          ),
        ),
        action: SnackBarAction(
          label: t.rangeRingRemove,
          onPressed: () => unawaited(rr.remove(r.id)),
        ),
      ),
    );
  }

  /// 長按點或自己位置的範圍環。
  Future<void> _addRangeRings(double lat, double lon) async {
    final rr = widget.rangeRings;
    if (rr == null || !mounted) return;
    // 還沒有定位時不能「以我為中心」（畫不出來，也點不到）。
    final spec = await RangeRingDialog.show(
      context,
      canFollowSelf: _fix != null,
    );
    if (spec == null) return;
    await rr.add(
      center: spec.followSelf ? null : (lat, lon),
      count: spec.count,
      spacingM: spec.spacingM,
      bearingLines: spec.bearingLines,
    );
  }

  void _showShape(String uid) {
    final sc = widget.shapes;
    final s = sc?.byUid(uid);
    if (sc == null || s == null) return;
    final t = AppLocalizations.of(context);
    final own = sc.isOwn(uid);
    final name = s.name.isEmpty ? shapeKindLabel(t, s.kind) : s.name;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          [
            '$name · ${shapeSubtitle(t, s, own: own)}',
            if (s.remarks.isNotEmpty) s.remarks,
          ].join('\n'),
        ),
        action: SnackBarAction(
          label: own ? t.delete : t.shapeHideLocal,
          onPressed: () => unawaited(sc.delete(uid)),
        ),
      ),
    );
  }

  String? _coordText((double, double) p) {
    final coords = widget.coords;
    if (coords == null) return null;
    final f =
        widget.displaySettings?.coordFormat ??
        DisplaySettings.defaultCoordFormat;
    return coords.format(p.$1, p.$2, f) ??
        coords.format(p.$1, p.$2, CoordFormatDto.degreesMinutesSeconds);
  }

  /// 準星座標的各種格式與「前往座標」；前往時移動地圖並可在該處放標記。
  Future<void> _openCoords({bool focusInput = false}) async {
    final coords = widget.coords;
    if (coords == null) return;
    final c = _center ?? await _map?.center();
    if (c == null || !mounted) return;
    final target = await CoordSheet.show(
      context,
      lat: c.$1,
      lon: c.$2,
      coords: coords,
      settings: widget.displaySettings,
      focusInput: focusInput,
    );
    if (target == null || !mounted) return;
    await _showOnMap(target.$1, target.$2, zoom: 16);
    if (!mounted) return;
    final t = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_coordText(target) ?? ''),
        action: widget.markers == null
            ? null
            : SnackBarAction(
                label: t.markHere,
                onPressed: () => unawaited(_addMarker(target.$1, target.$2)),
              ),
      ),
    );
  }

  /// 地圖目前是否為傾斜（3D）視角。
  bool _tilted = false;

  /// 按鈕狀態只跟著地圖回報的視角（onTiltChanged），手勢傾斜也同步。
  Future<void> _toggle3d() async {
    await _map?.toggle3d();
  }

  /// 地圖跟隨模式（ROADMAP 1.32）：定位鈕依序切換自由、跟隨、朝向；拖曳地圖回到自由。
  FollowMode _follow = FollowMode.free;

  /// 最近一次地圖停止時的視角（比例尺、指北針用）。
  MapCamera? _camera;

  /// 朝向模式下最新的手機朝向（真北方位角）。
  double? _heading;
  double? _appliedHeading;
  DateTime _headingAt = DateTime.fromMillisecondsSinceEpoch(0);
  StreamSubscription<double>? _headingSub;

  /// 上次跟隨移動到的位置，位置沒變就不重複移動地圖。
  (double, double)? _followedAt;

  /// 拖曳偵測：手指按下的位置，移動超過一段距離就離開跟隨。
  final Map<int, Offset> _pointerDown = {};

  /// 點底部自己的座標：回到自己位置（沒在跟隨時開始跟隨），不切換朝向模式。
  Future<void> _centerOnMe() async {
    final f = _fix;
    if (f == null) return _locateMe();
    if (_follow == FollowMode.free) _setFollow(FollowMode.follow);
    await _map?.moveTo(f.lat, f.lon);
  }

  Future<void> _locateMe() async {
    final f = _fix;
    if (f == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).locationUnavailable),
        ),
      );
      return;
    }
    final next = nextFollowMode(_follow, hasHeading: widget.heading.available);
    if (_follow == FollowMode.free) {
      await _map?.moveTo(f.lat, f.lon, zoom: 16);
      _followedAt = (f.lat, f.lon);
    }
    _setFollow(next);
  }

  /// 沿軌跡返回（ROADMAP 1.38）：把自己的軌跡反過來存成規劃路線並開始跟隨，
  /// 方向箭頭指向下一個檢查點；不送聊天回報。
  Future<void> _backtrack(Track track) async {
    final rp = widget.routePlans;
    if (rp == null || track.points.length < 2) return;
    final t = AppLocalizations.of(context);
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final r = await rp.add(
      name: t.backtrackName('${two(now.hour)}:${two(now.minute)}'),
      mode: TravelModeDto.walk,
      points: [
        for (final p in track.points.reversed)
          GeoPointDto(lat: p.lat, lon: p.lon),
      ],
    );
    if (!mounted) return;
    rp.follow(r.uid, report: false);
    Navigator.of(context).popUntil((route) => route.isFirst);
    final first = r.points.first;
    await _showOnMap(first.lat, first.lon, zoom: 16);
  }

  /// 全域搜尋（ROADMAP 1.33）：隊友、標記、圖形、路線、圍籬與座標。
  Future<void> _openSearch() async {
    // 與地圖一致：同一 uid 有即時單位時以即時位置為準，不列存檔的舊位置。
    final units = _mergedUnits();
    final markers = widget.markers?.markers ?? const [];
    final shared = {
      for (final r in [...?widget.mesh?.routes, ...?widget.tak?.routes])
        r.uid: r,
    };
    final items = <SearchItem>[
      for (final u in units.values)
        SearchItem(
          u.isContact ? SearchKind.contact : SearchKind.marker,
          u.uid,
          u.callsign,
          u.lat,
          u.lon,
        ),
      for (final m in markers)
        if (!units.containsKey(m.uid))
          SearchItem(
            SearchKind.marker,
            m.uid,
            m.name,
            m.lat,
            m.lon,
            detail: m.creatorCallsign,
          ),
      for (final sh in widget.shapes?.visible ?? const <MapShapeDto>[])
        if (sh.points.isNotEmpty)
          SearchItem(
            SearchKind.shape,
            sh.uid,
            sh.name,
            sh.points.first.lat,
            sh.points.first.lon,
            detail: sh.creatorCallsign,
          ),
      for (final r in widget.routePlans?.routes ?? const <PlannedRoute>[])
        if (r.points.isNotEmpty)
          SearchItem(
            SearchKind.route,
            r.uid,
            r.name,
            r.points.first.lat,
            r.points.first.lon,
            detail: r.ownerCallsign,
          ),
      // 隊友分享的路線（TAK、Mesh）。
      for (final r in shared.values)
        if (r.points.isNotEmpty)
          SearchItem(
            SearchKind.route,
            r.uid,
            r.name,
            r.points.first.lat,
            r.points.first.lon,
            detail: r.ownerCallsign,
          ),
      for (final f in widget.geofences?.fences ?? const <Geofence>[])
        if (f.points.isNotEmpty)
          SearchItem(
            SearchKind.fence,
            f.id,
            f.name,
            f.points.first.$1,
            f.points.first.$2,
          ),
    ];
    final fix = _fix;
    final hit = await Navigator.of(context).push<SearchHit>(
      MaterialPageRoute(
        builder: (_) => SearchPage(
          items: items,
          coords: widget.coords,
          from: fix == null ? null : (fix.lat, fix.lon),
        ),
      ),
    );
    if (hit == null || !mounted) return;
    await _showOnMap(hit.lat, hit.lon, zoom: 16);
  }

  /// 顯示某個地點（搜尋結果、圖形、警報等）：先離開跟隨，否則下次定位又拉回自己。
  Future<void> _showOnMap(double lat, double lon, {double? zoom}) async {
    _setFollow(FollowMode.free);
    await _map?.moveTo(lat, lon, zoom: zoom);
  }

  void _setFollow(FollowMode m) {
    if (m == _follow || !mounted) return;
    final wasHeading = _follow == FollowMode.heading;
    setState(() => _follow = m);
    if (m == FollowMode.heading) {
      _startHeading();
    } else {
      _stopHeading();
      if (wasHeading) {
        _heading = null;
        unawaited(_map?.resetNorth());
      }
    }
  }

  void _startHeading() {
    if (_headingSub != null) return;
    final f = _fix;
    _headingSub = widget.heading
        .headings(lat: f?.lat, lon: f?.lon)
        .listen(
          _onHeading,
          // 這支手機沒有可用的方向感測器：串流直接結束，退回跟隨並說明。
          onDone: _headingEnded,
          onError: (_) => _headingEnded(),
        );
  }

  void _headingEnded() {
    _headingSub = null;
    if (!mounted || _follow != FollowMode.heading) return;
    _setFollow(FollowMode.follow);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).headingUnavailable)),
    );
  }

  void _stopHeading() {
    unawaited(_headingSub?.cancel());
    _headingSub = null;
    _appliedHeading = null;
  }

  void _onHeading(double h) {
    if (!mounted || _follow != FollowMode.heading) return;
    final now = DateTime.now();
    final last = _appliedHeading;
    // 每 120 ms 最多轉一次、小於 2° 不轉，地圖不會抖。
    if (last != null &&
        (angleDiff(h, last) < 2 ||
            now.difference(_headingAt) < const Duration(milliseconds: 120))) {
      return;
    }
    _headingAt = now;
    _appliedHeading = h;
    setState(() => _heading = h);
    // 導航中位置由導航負責（吸附在路線上），這裡只轉方向，避免兩邊拉扯。
    if (widget.nav?.active ?? false) {
      unawaited(_map?.setBearing(h));
      return;
    }
    final f = _fix;
    if (f == null) return;
    _followedAt = (f.lat, f.lon);
    unawaited(_map?.follow(f.lat, f.lon, bearing: h, animate: false));
  }

  /// 位置更新時，跟隨或朝向模式把地圖移到自己（導航中由導航負責跟隨）。
  void _followFix() {
    if (_follow == FollowMode.free || _map == null) return;
    if (widget.nav?.active ?? false) return;
    final f = _fix;
    if (f == null) return;
    final prev = _followedAt;
    if (prev != null && distanceMeters(prev.$1, prev.$2, f.lat, f.lon) < 1) {
      return;
    }
    _followedAt = (f.lat, f.lon);
    unawaited(
      _map!.follow(
        f.lat,
        f.lon,
        bearing: _follow == FollowMode.heading ? _heading : null,
      ),
    );
  }

  void _onMapPointerDown(PointerDownEvent e) {
    _pointerDown[e.pointer] = e.position;
    _pointerLocal[e.pointer] = e.localPosition;
  }

  void _onMapPointerMove(PointerMoveEvent e) {
    final start = _pointerDown[e.pointer];
    // 只有單指拖曳才離開跟隨；兩指縮放、旋轉保留跟隨。
    if (start == null ||
        _follow == FollowMode.free ||
        _pointerDown.length != 1) {
      return;
    }
    if ((e.position - start).distance > 24) _setFollow(FollowMode.free);
  }

  void _onMapPointerUp(PointerEvent e) {
    _pointerDown.remove(e.pointer);
    _pointerLocal.remove(e.pointer);
  }

  /// 畫面上方的方位；朝向模式用最新朝向，其他用地圖回報的視角。
  double get _mapBearing =>
      _follow == FollowMode.heading ? (_heading ?? 0) : (_camera?.bearing ?? 0);

  Future<void> _northUp() async {
    if (_follow == FollowMode.heading) {
      _setFollow(FollowMode.follow);
    } else {
      await _map?.resetNorth();
    }
  }

  /// 啟動時檢查新版；有新版才跳提示，離線或失敗不打擾。
  Future<void> _checkUpdate() async {
    final updates = widget.updates;
    if (updates == null) return;
    if (await updates.checkOnLaunch() && mounted) {
      await showUpdatePrompt(context, updates);
    }
  }

  @override
  void dispose() {
    widget.tak?.removeListener(_syncUnits);
    widget.mesh?.removeListener(_syncUnits);
    widget.nav?.removeListener(_onNav);
    widget.markers?.removeListener(_syncUnits);
    widget.exercise?.removeListener(_syncUnits);
    widget.emergency?.removeListener(_syncUnits);
    widget.displaySettings?.removeListener(_syncUnits);
    widget.tracks?.removeListener(_onTracks);
    widget.geofences?.removeListener(_syncRoutes);
    widget.shapes?.removeListener(_syncRoutes);
    widget.rangeRings?.removeListener(_syncRoutes);
    widget.routePlans?.removeListener(_syncRoutes);
    _measure
      ..removeListener(_onMeasure)
      ..dispose();
    _lifecycle?.dispose();
    _ownFixChanged.dispose();
    _stopHeading();
    _tracksTimer?.cancel();
    _fadeTimer?.cancel();
    unawaited(_fixSub?.cancel());
    unawaited(_shareSub?.cancel());
    _statusTracker?.dispose();
    _chat?.removeListener(_checkRollCall);
    widget.tak?.removeListener(_checkJoinRequests);
    _chat?.removeListener(_recordChat);
    _chat?.removeListener(_flushCpReports);
    widget.emergency?.removeListener(_recordEmergency);
    widget.aar?.removeListener(_recordEmergency);
    if (_chat case final CombinedChat c) c.dispose();
    super.dispose();
  }

  /// 把 TAK Server 與 Mesh 收到的單位、自己的位置畫到地圖上（同一 uid 以較新的來源為準）。
  void _syncUnits() {
    _followFix();
    final tak = widget.tak;
    final fix = _fix;
    final units = _mergedUnits();
    // 軌跡在沒有地圖（例如 Windows）時也記錄。
    final tracks = widget.tracks;
    if (tracks != null) {
      // 自己的軌跡跟地圖上自己的位置用同一個來源。
      if (fix != null) tracks.addOwn(fix.lat, fix.lon);
      tracks.observeAll([
        for (final u in units.values)
          if (u.isContact)
            (
              uid: u.uid,
              callsign: u.callsign,
              lat: u.lat,
              lon: u.lon,
              receivedMs: u.receivedMs,
            ),
      ]);
    }
    // 跟隨規劃路線：到檢查點自動回報（ROADMAP 1.22）。
    if (fix != null) _checkCheckpoint(fix.lat, fix.lon);
    // 行動後檢討記錄（ROADMAP 1.21）。
    if (widget.aar case final aar? when aar.recording) {
      if (fix != null) {
        aar.position(
          AarRecorder.selfUid,
          tak?.callsign ?? '',
          fix.lat,
          fix.lon,
        );
      }
      for (final u in units.values) {
        if (u.isContact) {
          aar.position(u.uid, u.callsign, u.lat, u.lon, atMs: u.receivedMs);
        }
      }
    }
    // 追蹤中：面板上的距離方位跟著雙方位置更新。
    if (_measure.houndUid != null && mounted) setState(() {});
    if ((fix, _houndTarget()) case (final f?, final target?)) {
      final m = distanceMeters(f.lat, f.lon, target.$1, target.$2);
      if (_measure.checkArrival(m)) {
        unawaited(HapticFeedback.vibrate());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).houndArrived(_measure.houndName),
            ),
          ),
        );
      }
    }
    _checkFences(fix == null ? null : (fix.lat, fix.lon), units);
    final map = _map;
    if (map == null) return;
    final nav = widget.nav;
    final dest = nav?.active == true ? nav?.destination : null;
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    map.setUnits(
      _visibleUnits([
        if (fix != null)
          MapUnit(
            id: '__self',
            lat: fix.lat,
            lon: fix.lon,
            label: tak?.callsign ?? '',
            kind: MapUnitKind.self,
          ),
        for (final u in units.values)
          MapUnit(
            id: u.uid,
            lat: u.lat,
            lon: u.lon,
            label: _withCasualty(u.uid, u.callsign),
            kind: u.isContact ? MapUnitKind.contact : MapUnitKind.marker,
            color: u.isContact
                ? teamColorHex(u.team)
                : markerColorHex(u.cotType),
            frame: u.isContact ? null : unitFrameForCot(u.cotType),
            opacity: unitOpacity(
              unitFreshness(
                nowMs: now,
                receivedMs: u.receivedMs,
                staleMs: u.staleMs,
                agingAfter: u.agingAfter,
              ),
            ),
          ),
        // 匯入的別人標記若也即時收到，只畫即時那一份。
        for (final m in [...?widget.markers?.markers])
          if (!units.containsKey(m.uid))
            MapUnit(
              id: '$_ownMarkerPrefix${m.uid}',
              lat: m.lat,
              lon: m.lon,
              label: m.name,
              kind: MapUnitKind.marker,
              color: markerColorHex(markerCotType(m.affiliation)),
              frame: unitFrameForCot(markerCotType(m.affiliation)),
            ),
        for (final a in [...?widget.emergency?.incoming])
          if (EmergencyController.hasPosition(a))
            MapUnit(
              id: '$_emergencyPrefix${a.uid}',
              lat: a.lat,
              lon: a.lon,
              label: 'SOS ${a.callsign}',
              kind: MapUnitKind.emergency,
            ),
        if (dest != null)
          MapUnit(
            id: '__destination',
            lat: dest.lat,
            lon: dest.lon,
            label: '',
            kind: MapUnitKind.destination,
          ),
      ]),
    );
    _syncRoutes();
  }

  /// 依圖層開關（ROADMAP 1.36）過濾；自己、求救、目的地永遠顯示。
  List<MapUnit> _visibleUnits(List<MapUnit> units) {
    final ds = widget.displaySettings;
    if (ds == null || ds.hiddenLayers.isEmpty) return units;
    return [
      for (final u in units)
        if (switch (u.kind) {
          MapUnitKind.contact => ds.layerVisible(MapLayer.teammates),
          MapUnitKind.marker => ds.layerVisible(MapLayer.markers),
          _ => true,
        })
          u,
    ];
  }

  /// 自己的導航路線、量測、追蹤線、暴露路段永遠顯示。
  List<MapRoute> _visibleRoutes(List<MapRoute> routes) {
    final ds = widget.displaySettings;
    if (ds == null || ds.hiddenLayers.isEmpty) return routes;
    return [
      for (final r in routes)
        // 正在畫的草稿一律顯示，否則關掉圖層時會變成盲畫。
        if (r.id.endsWith(':draft') ||
            switch (r.kind) {
              MapRouteKind.shape ||
              MapRouteKind.fence ||
              MapRouteKind.ring => ds.layerVisible(MapLayer.drawings),
              MapRouteKind.team ||
              MapRouteKind.plan ||
              MapRouteKind.track => ds.layerVisible(MapLayer.routes),
              _ => true,
            })
          r,
    ];
  }

  /// TAK Server 與 Mesh 收到的單位；同一 uid 兩邊都有時取較新收到的。
  Map<String, TakUnit> _mergedUnits() {
    final out = <String, TakUnit>{};
    for (final u in [...?widget.mesh?.units, ...?widget.tak?.units]) {
      final old = out[u.uid];
      if (old == null || u.receivedMs >= old.receivedMs) out[u.uid] = u;
    }
    return out;
  }

  static final _noListen = ChangeNotifier();

  static const _ownMarkerPrefix = 'own-marker:';
  static const _emergencyPrefix = 'emergency:';

  /// 演練中倒地、救援中、陣亡的隊友在名稱後加註。
  String _withCasualty(String uid, String label) {
    final s = widget.exercise?.others[uid];
    if (s == null || s == CasualtyStateDto.alive || !mounted) return label;
    return '$label (${casualtyLabel(AppLocalizations.of(context), s)})';
  }

  /// 緊急求救頁：發出、取消、查看隊友的警報（點選警報移到地圖位置）。
  void _openEmergency() {
    final em = widget.emergency;
    if (em == null) return;
    _open(
      EmergencyPage(
        controller: em,
        onShowOnMap: (a) {
          Navigator.of(context).pop();
          unawaited(_showOnMap(a.lat, a.lon, zoom: 16));
        },
      ),
    );
  }

  Map<String, String> _contactNames() => {
    for (final u in [...?widget.mesh?.units, ...?widget.tak?.units])
      if (u.isContact) u.uid: u.callsign,
  };

  /// 點選地圖上的圓點：自己的標記可編輯、刪除；其他人顯示名稱與隊伍或備註。
  void _onUnitTap(String id) {
    if (id.startsWith(_emergencyPrefix) && widget.emergency != null) {
      _openEmergency();
      return;
    }
    if (id.startsWith(_ownMarkerPrefix)) {
      final m = widget.markers?.byUid(id.substring(_ownMarkerPrefix.length));
      if (m != null) unawaited(_showOwnMarker(m));
      return;
    }
    final t = AppLocalizations.of(context);
    final unit = _mergedUnits()[id];
    final label = id == '__self'
        ? (widget.tak?.callsign ?? '')
        : unit?.callsign ?? '';
    if (label.isEmpty) return;
    final extra = unit == null
        ? null
        : unit.isContact && unit.team != null
        ? t.unitTeamRole(
            teamColorLabel(t, unit.team!),
            teamRoleLabel(t, unit.role ?? defaultRole),
          )
        : unit.remarks;
    if (unit != null) {
      unawaited(_showUnitSheet(unit, extra));
      return;
    }
    final pos = _fix == null ? null : (_fix!.lat, _fix!.lon);
    final coord = pos == null ? null : _coordText(pos);
    final lines = [label, ?extra, ?coord];
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(lines.join('\n'))));
  }

  /// 隊友或收到的單位（ROADMAP 1.34）：資訊與快捷動作（私訊、導航、追蹤線）。
  Future<void> _showUnitSheet(TakUnit unit, String? extra) async {
    final t = AppLocalizations.of(context);
    final fix = _fix;
    final where = fix == null
        ? null
        : '${formatDistance(distanceMeters(fix.lat, fix.lon, unit.lat, unit.lon))}'
              ' ${formatBearing(bearingDegrees(fix.lat, fix.lon, unit.lat, unit.lon))}';
    final chat = _chat;
    final canNav = widget.nav != null && widget.routingData != null;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('unit-sheet'),
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: switch (teamColorHex(unit.team)) {
                  final h? => Color(
                    int.parse(h.substring(1), radix: 16) | 0xFF000000,
                  ),
                  null => Theme.of(c).colorScheme.surfaceContainerHighest,
                },
              ),
              title: Text(unit.callsign),
              subtitle: Text(
                [
                  ?extra,
                  ?_coordText((unit.lat, unit.lon)),
                  ?where,
                  ?_ageText(t, unit),
                ].join('\n'),
              ),
            ),
            const Divider(height: 1),
            if (chat != null && unit.isContact)
              ListTile(
                key: const Key('unit-dm'),
                leading: const Icon(Icons.chat_bubble_outline),
                title: Text(t.unitDirectMessage),
                onTap: () => Navigator.pop(c, 'dm'),
              ),
            if (canNav)
              ListTile(
                key: const Key('unit-nav'),
                leading: const Icon(Icons.directions),
                title: Text(t.unitNavigateTo),
                onTap: () => Navigator.pop(c, 'nav'),
              ),
            ListTile(
              key: const Key('unit-hound'),
              leading: const Icon(Icons.track_changes),
              title: Text(t.houndStart),
              onTap: () => Navigator.pop(c, 'hound'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'dm' when chat != null:
        _open(
          ConversationPage(
            controller: chat,
            tools: _chatTools,
            conversation: unit.uid,
            title: unit.callsign,
          ),
        );
      case 'nav':
        await _chooseNavMode(unit.lat, unit.lon);
      case 'hound':
        _measure.startHound(unit.uid, unit.callsign);
    }
  }

  /// 隊友名單（ROADMAP 1.34）：選一位後地圖移過去並開啟動作選單。
  Future<void> _openRoster() async {
    final uid = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => RosterPage(
          listenable: Listenable.merge([
            ?widget.tak,
            ?widget.mesh,
            ?_statusTracker,
          ]),
          units: () => _mergedUnits().values,
          statuses: () => _statusTracker?.statuses ?? const {},
          members: () => widget.tak?.roomMembers ?? const [],
          from: () => _fix == null ? null : (_fix!.lat, _fix!.lon),
        ),
      ),
    );
    if (uid == null || !mounted) return;
    final u = _mergedUnits()[uid];
    if (u == null) return;
    await _showOnMap(u.lat, u.lon, zoom: 16);
    if (mounted) _onUnitTap(uid);
  }

  /// 「3 分鐘前更新」或「已過期（5 分鐘前）」；剛更新時不顯示。
  String? _ageText(AppLocalizations t, TakUnit u) {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final f = unitFreshness(
      nowMs: now,
      receivedMs: u.receivedMs,
      staleMs: u.staleMs,
      agingAfter: u.agingAfter,
    );
    final min = minutesSince(nowMs: now, receivedMs: u.receivedMs);
    if (f == UnitFreshness.stale) return t.unitStale(min);
    if (min >= 1) return t.unitUpdatedAgo(min);
    return null;
  }

  Future<void> _showOwnMarker(MapMarkerDto m) async {
    final markers = widget.markers!;
    final t = AppLocalizations.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(m.name),
              subtitle: Text(
                [
                  affiliationLabel(t, m.affiliation),
                  if (m.remarks.isNotEmpty) m.remarks,
                  if (m.creatorCallsign.isNotEmpty)
                    t.markerBy(m.creatorCallsign),
                ].join('\n'),
              ),
            ),
            if (markers.photoPath(m.uid) case final photo?)
              MarkerPhotoThumb(
                path: photo,
                onTap: () => Navigator.pop(c, 'view-photo'),
              ),
            ListTile(
              key: const Key('marker-edit'),
              leading: const Icon(Icons.edit),
              title: Text(t.markerEdit),
              onTap: () => Navigator.pop(c, 'edit'),
            ),
            if (widget.photos != null)
              ListTile(
                key: const Key('marker-photo'),
                leading: const Icon(Icons.add_a_photo_outlined),
                title: Text(
                  markers.photoPath(m.uid) == null
                      ? t.markerPhotoAdd
                      : t.markerPhotoReplace,
                ),
                onTap: () => Navigator.pop(c, 'photo'),
              ),
            if (widget.nav != null)
              ListTile(
                key: const Key('marker-nav'),
                leading: const Icon(Icons.directions),
                title: Text(t.navHere),
                onTap: () => Navigator.pop(c, 'nav'),
              ),
            ListTile(
              key: const Key('marker-delete'),
              leading: const Icon(Icons.delete_outline),
              title: Text(t.delete),
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'view-photo':
        final photo = markers.photoPath(m.uid);
        if (photo != null) {
          _open(
            MarkerPhotoPage(
              title: m.name,
              path: photo,
              onRemove: () => markers.removePhoto(m.uid),
            ),
          );
        }
      case 'photo':
        final path = await _pickPhoto();
        if (path != null) await _savePhoto(m.uid, path);
      case 'edit':
        final e = await showMarkerEditor(
          context,
          title: t.markerEdit,
          name: m.name,
          affiliation: m.affiliation,
          remarks: m.remarks,
        );
        if (e != null) {
          await markers.update(
            m.uid,
            name: e.name,
            affiliation: e.affiliation,
            remarks: e.remarks,
          );
        }
      case 'nav':
        await _chooseNavMode(m.lat, m.lon);
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            content: Text(t.markerDeleteConfirm(m.name)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(t.cancel),
              ),
              FilledButton(
                key: const Key('marker-delete-confirm'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(t.delete),
              ),
            ],
          ),
        );
        if (ok == true) await markers.delete(m.uid);
    }
  }

  Future<void> _addMarker(
    double lat,
    double lon, {
    String? name,
    MarkerAffiliationDto? affiliation,
    String remarks = '',
  }) async {
    final markers = widget.markers;
    if (markers == null) return;
    final t = AppLocalizations.of(context);
    final callsign = widget.tak?.callsign ?? '';
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${two(now.hour)}${two(now.minute)}${two(now.second)}';
    final e = await showMarkerEditor(
      context,
      title: t.markerNew,
      name: name ?? (callsign.isEmpty ? 'M.$stamp' : '$callsign.$stamp'),
      affiliation: affiliation ?? MarkerAffiliationDto.hostile,
      remarks: remarks,
    );
    if (e == null) return;
    await markers.add(
      name: e.name,
      affiliation: e.affiliation,
      lat: lat,
      lon: lon,
      remarks: e.remarks,
    );
    if (!mounted) return;
    final shared =
        (widget.tak?.active ?? false) || (widget.mesh?.active ?? false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(shared ? t.markerShared : t.markerLocalOnly)),
    );
  }

  /// 隊友分享的路線（TAK Server 優先，同一 uid 只畫一次）。
  Map<String, SharedRouteDto> get _teamRoutes => {
    for (final r in [...?widget.mesh?.routes, ...?widget.tak?.routes]) r.uid: r,
  };

  void _syncRoutes() {
    final map = _map;
    if (map == null) return;
    final own = widget.nav?.route;
    final units = _mergedUnits();
    map.setRoutes(
      _visibleRoutes([
        if (own != null)
          MapRoute(
            id: '__own',
            points: [for (final p in own.points) (p.lat, p.lon)],
            kind: MapRouteKind.own,
          ),
        for (final r in _teamRoutes.values)
          MapRoute(
            id: r.uid,
            points: [for (final p in r.points) (p.lat, p.lon)],
            kind: MapRouteKind.team,
          ),
        if ((_measure.from, _center) case (final f?, final c?))
          MapRoute(id: 'rb:live', points: [f, c], kind: MapRouteKind.measure),
        for (final l in _measure.pinned)
          MapRoute(
            id: l.id,
            points: [l.from, l.to],
            kind: MapRouteKind.measure,
          ),
        if ((_fix, _houndTarget()) case (final f?, final target?))
          MapRoute(
            id: 'hound',
            points: [(f.lat, f.lon), target],
            kind: MapRouteKind.hound,
          ),
        for (final g in [...?widget.geofences?.fences])
          if (g.enabled)
            MapRoute(
              id: 'fence:${g.id}',
              points: g.outline(),
              kind: MapRouteKind.fence,
            ),
        if (widget.shapes case final sc?) ...[
          for (final s in sc.visible)
            MapRoute(
              id: 'shape:${s.uid}',
              points: sc.geometry.outline(s),
              kind: MapRouteKind.shape,
              color: argbHex(s.strokeArgb),
              fillColor: s.fillArgb == null || s.kind == ShapeKindDto.polyline
                  ? null
                  : argbHex(s.fillArgb!),
              fillOpacity: s.fillArgb == null
                  ? 0
                  : ((s.fillArgb! >> 24) & 0xFF) / 255,
            ),
          if (_shapeDraft case final d?)
            MapRoute(
              id: 'shape:draft',
              points: d.kind == ShapeKindDto.circle
                  ? (_shapeDraftRadius() >= 1
                        ? sc.geometry.outline(
                            MapShapeDto(
                              uid: 'draft',
                              name: '',
                              kind: ShapeKindDto.circle,
                              points: [
                                GeoPointDto(
                                  lat: d.points.first.$1,
                                  lon: d.points.first.$2,
                                ),
                              ],
                              radiusM: _shapeDraftRadius(),
                              strokeArgb: 0xFFFFEB3B,
                              strokeWeight: 3,
                              remarks: '',
                              creatorUid: '',
                              creatorCallsign: '',
                              timestampMs: 0,
                              staleMs: 0,
                            ),
                          )
                        : const [])
                  : [
                      ..._shapeDraftPoints(),
                      if (d.kind != ShapeKindDto.polyline &&
                          _shapeDraftPoints().length > 2)
                        _shapeDraftPoints().first,
                    ],
              kind: _draftIsRoute ? MapRouteKind.plan : MapRouteKind.shape,
            ),
        ],
        if (widget.routePlans case final rp?)
          for (final r in rp.routes)
            MapRoute(
              id: '${RoutePlanController.linePrefix}${r.uid}',
              points: [for (final p in r.points) (p.lat, p.lon)],
              kind: MapRouteKind.plan,
            ),
        if (widget.rangeRings case final rr?)
          for (final r in rr.rings)
            for (final l in r.lines(
              _fix == null ? null : (_fix!.lat, _fix!.lon),
            ))
              MapRoute(id: l.id, points: l.points, kind: MapRouteKind.ring),
        if (_exposure case final s?)
          for (final (i, line) in exposedStretches(s).indexed)
            MapRoute(
              id: '__exposure:$i',
              points: line,
              kind: MapRouteKind.exposure,
            ),
        if (_fenceDraft case final d?)
          MapRoute(
            id: 'fence:draft',
            points: [...d, ?_center],
            kind: MapRouteKind.fence,
          ),
        if (widget.tracks case final tr? when tr.visible)
          for (final t in tr.tracks)
            MapRoute(
              id: 'track:${t.uid}',
              points: [for (final p in t.points) (p.lat, p.lon)],
              kind: MapRouteKind.track,
              color: t.uid == TrackController.selfId
                  ? null
                  : teamColorHex(units[t.uid]?.team),
            ),
      ]),
    );
  }

  void _onNav() {
    _syncUnits();
    final nav = widget.nav;
    final p = nav?.progress;
    if (nav?.phase == NavPhase.navigating && p != null) {
      _map?.moveTo(p.snapped.lat, p.snapped.lon);
    }
  }

  void _showTeamRoute(String id) {
    final r = _teamRoutes[id];
    if (r == null) return;
    final t = AppLocalizations.of(context);
    final name = r.ownerCallsign.isNotEmpty ? r.ownerCallsign : r.name;
    final eta = r.etaMs;
    final left = r.remainingM;
    final text = eta == null || left == null
        ? t.teamRouteNoProgress(name)
        : t.teamRouteInfo(
            name,
            TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(eta))
                .format(context),
            distanceText(t, left),
          );
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// 長按地圖：放標記，或導航到這裡。
  /// 按在地圖上的手指（地圖座標），圓形快捷選單用。
  final Map<int, Offset> _pointerLocal = {};

  /// 開著的圓形快捷選單：畫面位置與地圖位置（ROADMAP 1.35）。
  ({Offset at, double lat, double lon})? _radial;

  /// 長按可做的事（ROADMAP 1.35）：分段列在完整清單；[quick] 的前幾項放在圓形選單。
  List<
    ({String id, Key key, IconData icon, String label, int group, bool quick})
  >
  _longPressActions(AppLocalizations t) {
    final nav = widget.nav;
    return [
      // 0：標記與繪圖
      if (widget.markers != null)
        (
          id: 'marker',
          key: const Key('add-marker'),
          icon: Icons.add_location_alt,
          label: t.markerAddHere,
          group: 0,
          quick: true,
        ),
      if (widget.casualties != null)
        (
          id: 'casualty',
          key: const Key('casualty-here'),
          icon: Icons.personal_injury_outlined,
          label: t.casualtyAddHere,
          group: 0,
          quick: false,
        ),
      if (widget.shapes != null)
        (
          id: 'shape',
          key: const Key('shape-here'),
          icon: Icons.draw_outlined,
          label: t.shapeDrawHere,
          group: 0,
          quick: true,
        ),
      if (widget.routePlans != null)
        (
          id: 'route-plan',
          key: const Key('route-plan-here'),
          icon: Icons.route_outlined,
          label: t.routePlanHere,
          group: 0,
          quick: false,
        ),
      if (widget.rangeRings != null)
        (
          id: 'rings',
          key: const Key('rings-here'),
          icon: Icons.track_changes,
          label: t.rangeRingsHere,
          group: 0,
          quick: true,
        ),
      if (widget.rangeRings?.rings.isNotEmpty ?? false)
        (
          id: 'rings-clear',
          key: const Key('rings-clear'),
          icon: Icons.layers_clear_outlined,
          label: t.rangeRingsClear,
          group: 0,
          quick: false,
        ),
      if (widget.geofences != null) ...[
        (
          id: 'fence-circle',
          key: const Key('fence-circle-here'),
          icon: Icons.radio_button_unchecked,
          label: t.fenceCircleHere,
          group: 0,
          quick: false,
        ),
        (
          id: 'fence-polygon',
          key: const Key('fence-polygon-here'),
          icon: Icons.pentagon_outlined,
          label: t.fencePolygonHere,
          group: 0,
          quick: false,
        ),
      ],
      // 1：量測與地形
      (
        id: 'measure',
        key: const Key('measure-from-here'),
        icon: Icons.straighten,
        label: t.measureFromHere,
        group: 1,
        quick: true,
      ),
      if (widget.terrain != null) ...[
        (
          id: 'los',
          key: const Key('los-here'),
          icon: Icons.visibility_outlined,
          label: t.losHere,
          group: 1,
          quick: true,
        ),
        (
          id: 'elevation',
          key: const Key('elevation-here'),
          icon: Icons.terrain_outlined,
          label: t.elevationHere,
          group: 1,
          quick: false,
        ),
        (
          id: 'viewshed',
          key: const Key('viewshed-here'),
          icon: Icons.radar,
          label: t.viewshedHere,
          group: 1,
          quick: false,
        ),
        (
          id: 'hlz',
          key: const Key('hlz-here'),
          icon: Icons.flight_land,
          label: t.hlzHere,
          group: 1,
          quick: false,
        ),
        if (widget.routePlans?.routes.isNotEmpty ?? false)
          (
            id: 'exposure',
            key: const Key('exposure-here'),
            icon: Icons.remove_red_eye_outlined,
            label: t.exposureHere,
            group: 1,
            quick: false,
          ),
      ],
      // 2：導航
      if (nav != null) ...[
        (
          id: 'nav-walk',
          key: const Key('nav-here-walk'),
          icon: Icons.directions_walk,
          label: t.navHereWalk,
          group: 2,
          quick: true,
        ),
        (
          id: 'nav-drive',
          key: const Key('nav-here-drive'),
          icon: Icons.directions_car,
          label: t.navHereDrive,
          group: 2,
          quick: false,
        ),
      ],
    ];
  }

  /// 長按地圖：手指旁出現圓形快捷選單；拿不到手指位置時直接開完整清單。
  Future<void> _onLongPress(double lat, double lon) async {
    if (_areaSelect) return;
    // 長按成立時給一下觸感，手指不用離開地圖就知道選單出來了。
    unawaited(HapticFeedback.selectionClick());
    // 長按地圖開始量測、畫圖等就地操作時，先收起面板，免得蓋住操作面板與地圖按鈕。
    _closePanel();
    // 只有一根手指按著時才知道長按在哪裡；其他情況（多指、滑鼠）開完整清單。
    final at = _pointerLocal.length == 1 ? _pointerLocal.values.first : null;
    if (at == null) {
      await _showLongPressSheet(lat, lon);
      return;
    }
    setState(() => _radial = (at: at, lat: lat, lon: lon));
  }

  Widget _radialMenu(AppLocalizations t) {
    final r = _radial!;
    final quick = [
      for (final a in _longPressActions(t))
        if (a.quick)
          RadialItem(
            id: a.id,
            icon: a.icon,
            label: _radialLabel(t, a.id, a.label),
          ),
    ].take(6).toList();
    return RadialMenu(
      at: r.at,
      items: quick,
      moreLabel: t.navMore,
      title: _coordText((r.lat, r.lon)),
      onDismiss: () => setState(() => _radial = null),
      onMore: () {
        setState(() => _radial = null);
        unawaited(_showLongPressSheet(r.lat, r.lon));
      },
      onSelect: (id) {
        setState(() => _radial = null);
        unawaited(_runLongPress(id, r.lat, r.lon));
      },
    );
  }

  /// 圓形選單空間小，用短字。
  String _radialLabel(AppLocalizations t, String id, String full) =>
      switch (id) {
        'marker' => t.radialMarker,
        'shape' => t.radialShape,
        'rings' => t.radialRings,
        'measure' => t.radialMeasure,
        'los' => t.radialLos,
        'nav-walk' => t.radialWalk,
        _ => full,
      };

  /// 長按的完整清單：分段、可捲動（項目多時不會超出畫面）。
  Future<void> _showLongPressSheet(double lat, double lon) async {
    final t = AppLocalizations.of(context);
    final actions = _longPressActions(t);
    final groups = [t.lpGroupMark, t.lpGroupMeasure, t.lpGroupNav];
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.75,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(
                  _coordText((lat, lon)) ??
                      '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}',
                ),
              ),
              for (final (g, name) in groups.indexed)
                if (actions.any((a) => a.group == g)) ...[
                  SectionLabel(
                    name,
                    key: Key('lp-group-$g'),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  ),
                  for (final a in actions)
                    if (a.group == g)
                      ListTile(
                        key: a.key,
                        leading: Icon(a.icon),
                        title: Text(a.label),
                        onTap: () => Navigator.pop(c, a.id),
                      ),
                ],
            ],
          ),
        ),
      ),
    );
    if (choice != null) await _runLongPress(choice, lat, lon);
  }

  Future<void> _runLongPress(String choice, double lat, double lon) async {
    if (!mounted) return;
    final nav = widget.nav;
    switch (choice) {
      case 'los':
        await _openLineOfSight(lat, lon);
      case 'elevation':
        await _showElevation(lat, lon);
      case 'hlz':
        await _checkHlz(lat, lon);
      case 'viewshed':
        await _runViewshed(lat, lon);
      case 'exposure':
        await _runExposure(lat, lon);
      case 'marker':
        await _addMarker(lat, lon);
      case 'casualty':
        if (widget.casualties case final cc? when mounted) {
          await CasualtyPage.addAndEdit(context, cc, position: (lat, lon));
        }
      case 'shape':
        await _startShape(lat, lon);
      case 'route-plan':
        _measure.cancelMeasure();
        setState(() {
          _fenceDraft = null;
          _draftIsRoute = true;
          _shapeDraft = (kind: ShapeKindDto.polyline, points: [(lat, lon)]);
        });
        await _updateCenter();
        _syncRoutes();
      case 'rings':
        await _addRangeRings(lat, lon);
      case 'rings-clear':
        await widget.rangeRings?.clear();
      case 'fence-circle':
        await _createFence([(lat, lon)], 100);
      case 'fence-polygon':
        setState(() {
          _shapeDraft = null;
          _fenceDraft = [(lat, lon)];
        });
        await _updateCenter();
        _syncRoutes();
      case 'measure':
        if (_shapeDraft != null) setState(() => _shapeDraft = null);
        _measure.startMeasure(lat, lon);
        // 準星還沒有位置時先記下，讓線馬上出現。
        await _updateCenter();
      case 'nav-walk':
        await nav?.planTo(
          GeoPointDto(lat: lat, lon: lon),
          mode: TravelModeDto.walk,
        );
      case 'nav-drive':
        await nav?.planTo(
          GeoPointDto(lat: lat, lon: lon),
          mode: TravelModeDto.drive,
        );
    }
  }

  /// 可視範圍（ROADMAP 1.25）：目前顯示的結果與半徑；計算中時 [_viewshedBusy]。
  ViewshedDto? _viewshed;
  double _viewshedRadius = 0;
  bool _viewshedBusy = false;
  (int, int)? _viewshedProgress;
  String? _viewshedError;

  Future<void> _runViewshed(double lat, double lon) async {
    final service = widget.terrain;
    if (service == null || !mounted || _viewshedBusy) return;
    final p = await showViewshedDialog(context);
    if (p == null || !mounted) return;
    setState(() {
      _viewshedBusy = true;
      _viewshedProgress = null;
      _viewshedError = null;
    });
    try {
      final v = await service.viewshed(
        (lat, lon),
        p.radiusM,
        observerHeightM: p.observerHeightM,
        targetHeightM: p.targetHeightM,
        onDownload: (d, n) {
          if (mounted) setState(() => _viewshedProgress = (d, n));
        },
        confirmDownload: (n) async =>
            mounted && await confirmTerrainDownload(context, n),
      );
      if (!mounted) return;
      setState(() {
        _viewshed = v;
        _viewshedRadius = p.radiusM;
      });
      await _map?.setOverlay(
        MapImageOverlay(
          png: v.png,
          north: v.north,
          south: v.south,
          east: v.east,
          west: v.west,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _viewshedError = terrainErrorCode(e));
    } finally {
      if (mounted) setState(() => _viewshedBusy = false);
    }
  }

  void _clearViewshed() {
    setState(() {
      _viewshed = null;
      _viewshedError = null;
    });
    unawaited(_map?.setOverlay(null));
  }

  Widget? _viewshedPanel(AppLocalizations t) {
    final String text;
    if (_viewshedBusy) {
      text = _viewshedProgress == null
          ? t.viewshedCalculating
          : t.losDownloading(_viewshedProgress!.$1, _viewshedProgress!.$2);
    } else if (_viewshedError case final code?) {
      text = switch (code) {
        'TERRAIN_DOWNLOAD' || 'TERRAIN_INVALID' => t.losErrorDownload,
        'TERRAIN_TOO_MANY_TILES' => t.losErrorTooManyTiles,
        'TERRAIN_CANCELLED' => t.losCancelled,
        'TERRAIN_MISSING' => t.losErrorMissing,
        'TERRAIN_TOO_FAR' => t.viewshedErrorTooLarge,
        'TERRAIN_UNSUPPORTED_AREA' => t.viewshedErrorArea,
        _ => t.losErrorUnknown(code),
      };
    } else if (_viewshed case final v?) {
      text = t.viewshedResult(
        formatDistance(_viewshedRadius),
        (v.visibleFraction * 100).round(),
      );
    } else {
      return null;
    }
    return Material(
      key: const Key('viewshed-panel'),
      color: NexTakColors.hud,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexTakRadius.m),
        side: const BorderSide(color: NexTakColors.hudBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Expanded(child: Text(text)),
            if (!_viewshedBusy)
              TextButton(
                key: const Key('viewshed-clear'),
                onPressed: _clearViewshed,
                child: Text(t.viewshedClear),
              ),
          ],
        ),
      ),
    );
  }

  /// 路線暴露檢查（ROADMAP 1.26）：結果與路線名稱。
  List<ExposureSampleDto>? _exposure;
  String _exposureRoute = '';
  String? _exposureRouteUid;
  bool _exposureBusy = false;
  (int, int)? _exposureProgress;
  String? _exposureError;

  Future<void> _runExposure(double lat, double lon) async {
    final service = widget.terrain;
    final plans = widget.routePlans;
    if (service == null || plans == null || !mounted || _exposureBusy) return;
    final t = AppLocalizations.of(context);
    final route = await showModalBottomSheet<PlannedRoute>(
      context: context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(t.exposurePickRoute)),
            for (final r in plans.routes)
              ListTile(
                key: Key('exposure-route-${r.uid}'),
                leading: const Icon(Icons.route_outlined),
                title: Text(r.name),
                onTap: () => Navigator.pop(c, r),
              ),
          ],
        ),
      ),
    );
    if (route == null || !mounted) return;
    setState(() {
      _exposureBusy = true;
      _exposureProgress = null;
      _exposureError = null;
      _exposureRoute = route.name;
      _exposureRouteUid = route.uid;
      // 先清掉上一次的結果，避免失敗時留下別條路線的紅線。
      _exposure = null;
    });
    _syncRoutes();
    try {
      final s = await service.routeExposure(
        (lat, lon),
        route.points,
        onDownload: (d, n) {
          if (mounted) setState(() => _exposureProgress = (d, n));
        },
        confirmDownload: (n) async =>
            mounted && await confirmTerrainDownload(context, n),
      );
      if (mounted) setState(() => _exposure = s);
    } catch (e) {
      if (mounted) setState(() => _exposureError = terrainErrorCode(e));
    } finally {
      if (mounted) setState(() => _exposureBusy = false);
    }
    _syncRoutes();
  }

  void _clearExposure() {
    setState(() {
      _exposure = null;
      _exposureError = null;
    });
    _syncRoutes();
  }

  Widget? _exposurePanel(AppLocalizations t) {
    final String text;
    if (_exposureBusy) {
      text = _exposureProgress == null
          ? t.exposureCalculating
          : t.losDownloading(_exposureProgress!.$1, _exposureProgress!.$2);
    } else if (_exposureError case final code?) {
      text = switch (code) {
        'TERRAIN_DOWNLOAD' || 'TERRAIN_INVALID' => t.losErrorDownload,
        'TERRAIN_TOO_MANY_TILES' => t.losErrorTooManyTiles,
        'TERRAIN_CANCELLED' => t.losCancelled,
        'TERRAIN_TOO_FAR' => t.losErrorTooFar,
        _ => t.losErrorUnknown(code),
      };
    } else if (_exposure case final s?) {
      final (seen, total) = exposedLength(s);
      final base = seen <= 0
          ? t.exposureNone(_exposureRoute)
          : t.exposureResult(
              _exposureRoute,
              formatDistance(seen),
              total <= 0 ? 0 : (seen / total * 100).round(),
            );
      text = s.any((x) => x.outOfRange)
          ? '$base ${t.exposureOutOfRange}'
          : base;
    } else {
      return null;
    }
    return Material(
      key: const Key('exposure-panel'),
      color: NexTakColors.hud,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexTakRadius.m),
        side: const BorderSide(color: NexTakColors.hudBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Expanded(child: Text(text)),
            if (!_exposureBusy)
              TextButton(
                key: const Key('exposure-clear'),
                onPressed: _clearExposure,
                child: Text(t.viewshedClear),
              ),
          ],
        ),
      ),
    );
  }

  /// 從自己的位置到 (lat, lon) 的通視分析。
  Future<void> _openLineOfSight(double lat, double lon) async {
    final service = widget.terrain;
    if (service == null || !mounted) return;
    final fix = _fix;
    if (fix == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).losNeedFix)),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LineOfSightPage(
          service: service,
          from: (fix.lat, fix.lon),
          to: (lat, lon),
        ),
      ),
    );
  }

  /// 直升機降落區坡度檢查（ROADMAP 1.29），可直接標記成友軍降落區。
  Future<void> _checkHlz(double lat, double lon) async {
    final service = widget.terrain;
    if (service == null || !mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => HlzSheet(
        service: service,
        center: (lat, lon),
        onMark: widget.markers == null
            ? null
            : (d, r) => unawaited(
                _addMarker(
                  lat,
                  lon,
                  name: 'HLZ',
                  affiliation: MarkerAffiliationDto.friendly,
                  // 送給隊友的文字一律英文縮寫，和傷患後送一致。
                  remarks: hlzRemarks(d, r),
                ),
              ),
      ),
    );
  }

  /// 單點海拔與和自己的高差（ROADMAP 1.28）。
  Future<void> _showElevation(double lat, double lon) async {
    final service = widget.terrain;
    if (service == null || !mounted) return;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final fix = _fix;
    messenger.showSnackBar(SnackBar(content: Text(t.elevationLooking)));
    String text;
    try {
      final here = (await service.elevations(
        [(lat, lon)],
        confirmDownload: (n) async =>
            mounted && await confirmTerrainDownload(context, n),
      )).first;
      if (here == null) {
        text = t.elevationNoData;
      } else {
        text = t.elevationResult(here.round());
        // 自己的高程只用已下載的快取，不為此另外下載。
        final mine = fix == null
            ? null
            : await service.cachedElevation((fix.lat, fix.lon));
        if (mine != null) {
          text += '\n${t.elevationFromYou(signedMeters(here - mine))}';
        }
      }
    } catch (e) {
      text = switch (terrainErrorCode(e)) {
        'TERRAIN_DOWNLOAD' || 'TERRAIN_INVALID' => t.losErrorDownload,
        'TERRAIN_TOO_MANY_TILES' => t.losErrorTooManyTiles,
        'TERRAIN_CANCELLED' => t.losCancelled,
        'TERRAIN_MISSING' => t.losErrorMissing,
        final code => t.losErrorUnknown(code),
      };
    }
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(key: const Key('elevation-result'), content: Text(text)),
      );
  }

  /// 選圖形種類，以長按點為第一點開始畫。
  Future<void> _startShape(double lat, double lon) async {
    if (!mounted) return;
    final t = AppLocalizations.of(context);
    final kind = await showModalBottomSheet<ShapeKindDto>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final k in ShapeKindDto.values)
              ListTile(
                key: Key('shape-kind-${k.name}'),
                leading: Icon(shapeKindIcon(k)),
                title: Text(shapeKindLabel(t, k)),
                onTap: () => Navigator.pop(c, k),
              ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    _measure.cancelMeasure();
    setState(() {
      _fenceDraft = null;
      _draftIsRoute = false;
      _shapeDraft = (kind: kind, points: [(lat, lon)]);
    });
    await _updateCenter();
    _syncRoutes();
  }

  Future<void> _chooseNavMode(double lat, double lon) async {
    final nav = widget.nav;
    if (nav == null) return;
    final t = AppLocalizations.of(context);
    final mode = await showModalBottomSheet<TravelModeDto>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.directions_car),
              title: Text(t.navModeDrive),
              onTap: () => Navigator.pop(c, TravelModeDto.drive),
            ),
            ListTile(
              leading: const Icon(Icons.directions_walk),
              title: Text(t.navModeWalk),
              onTap: () => Navigator.pop(c, TravelModeDto.walk),
            ),
          ],
        ),
      ),
    );
    if (mode != null) {
      await nav.planTo(
        GeoPointDto(lat: lat, lon: lon),
        mode: mode,
      );
    }
  }

  void _openNav() {
    final nav = widget.nav;
    final data = widget.routingData;
    if (nav == null || data == null) return;
    _open(
      NavPage(
        nav: nav,
        data: data,
        currentBounds: () async => _map?.visibleBounds(),
      ),
    );
  }

  void _open(Widget page) {
    _dismissRadial();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _dismissRadial() {
    if (_radial != null) setState(() => _radial = null);
  }

  /// 目前開著的半屏面板（ROADMAP 0.14）：id 與面板內第一頁。
  ({String id, WidgetBuilder root})? _panel;
  var _panelNav = GlobalKey<NavigatorState>();

  void _openPanel(String id, WidgetBuilder root) {
    _dismissRadial();
    // 同一個面板再按一次就關掉（像 ATAK 的工具列）。
    if (_panel?.id == id) {
      _closePanel();
      return;
    }
    setState(() {
      _panelNav = GlobalKey<NavigatorState>();
      _panel = (id: id, root: root);
    });
  }

  void _closePanel() {
    if (_panel != null) setState(() => _panel = null);
  }

  late final _chatTools = ChatTools(
    photos: widget.chatPhotos,
    recorder: widget.voiceRecorder,
    player: widget.voicePlayer,
    onShowOnMap: (lat, lon) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      unawaited(_showOnMap(lat, lon, zoom: 16));
    },
  );

  /// 聊天開在半屏面板（可看到地圖、可調透明度），面板右上可改成全螢幕。
  void _openChat() {
    final chat = _chat;
    if (chat == null) return;
    _openPanel(
      'chat',
      (_) => ChatListPage(controller: chat, tools: _chatTools),
    );
  }

  void _openOffline() {
    _dismissRadial();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OfflinePage(
          controller: widget.maps.offline,
          currentBounds: () async => _map?.visibleBounds(),
          // 有地圖時回到地圖框選範圍；沒有地圖（不支援的平台）時用目前範圍。
          onSelectArea: _map == null ? null : _startAreaSelect,
        ),
      ),
    );
  }

  /// 正在地圖上框選離線下載範圍（ROADMAP 1.37）。
  bool _areaSelect = false;

  Future<void> _startAreaSelect() async {
    _closePanel();
    _setFollow(FollowMode.free);
    // 框選以北朝上、平面視角換算經緯度。
    if (_tilted) await _map?.toggle3d();
    await _map?.resetNorth();
    if (mounted) setState(() => _areaSelect = true);
  }

  Future<void> _finishAreaSelect(Rect fraction) async {
    // 換算假設北朝上、平面視角；萬一地圖被轉動或傾斜，先轉回來讓使用者再確認一次。
    if (_camera case final c? when c.bearing.abs() > 0.5 || c.tilt > 0.5) {
      if (_tilted) await _map?.toggle3d();
      await _map?.resetNorth();
      return;
    }
    final view = await _map?.visibleBounds();
    if (!mounted) return;
    setState(() => _areaSelect = false);
    if (view == null) return;
    await DownloadSheet.show(
      context,
      controller: widget.maps.offline,
      basemap: widget.maps.store.selected,
      bounds: boundsFromFraction(view, fraction),
    );
    // 回到離線地圖頁看下載進度。
    if (mounted) _openOffline();
  }

  Future<void> _openCasualties(CasualtyController cc) async {
    final fix = _fix;
    final at = fix == null ? await _map?.center() : (fix.lat, fix.lon);
    if (!mounted) return;
    final mgrs = fix == null
        ? null
        : widget.coords?.format(fix.lat, fix.lon, CoordFormatDto.mgrs);
    _open(
      CasualtyPage(
        controller: cc,
        position: at,
        myMgrs: mgrs == null ? null : mgrs10m(mgrs),
      ),
    );
  }

  /// 把照片存到標記；失敗時提示並回傳 false。
  Future<bool> _savePhoto(String uid, String path) async {
    try {
      await widget.markers?.setPhoto(uid, path);
      return true;
    } on FileSystemException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).photoFailed)),
        );
      }
      return false;
    }
  }

  /// 選相機或相簿，回傳照片暫存檔路徑；取消為 null。
  Future<String?> _pickPhoto() async {
    final photos = widget.photos;
    if (photos == null) return null;
    final t = AppLocalizations.of(context);
    final camera = photos.canTakePhoto
        ? await showModalBottomSheet<bool>(
            context: context,
            builder: (c) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    key: const Key('photo-camera'),
                    leading: const Icon(Icons.photo_camera_outlined),
                    title: Text(t.photoTake),
                    onTap: () => Navigator.pop(c, true),
                  ),
                  ListTile(
                    key: const Key('photo-gallery'),
                    leading: const Icon(Icons.photo_library_outlined),
                    title: Text(t.photoChoose),
                    onTap: () => Navigator.pop(c, false),
                  ),
                ],
              ),
            ),
          )
        : false;
    if (camera == null || !mounted) return null;
    try {
      return await photos.pick(camera: camera);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.photoFailed)));
      }
      return null;
    }
  }

  /// 拍照標記（ROADMAP 1.13）：位置依序用照片的拍攝位置、自己的定位、地圖準星。
  Future<void> _addPhotoMarker() async {
    final markers = widget.markers;
    final photos = widget.photos;
    if (markers == null || photos == null) return;
    final t = AppLocalizations.of(context);
    final path = await _pickPhoto();
    if (path == null || !mounted) return;
    final exif = await photos.location(path).catchError((_) => null);
    final fix = _fix;
    final center = exif == null && fix == null ? await _map?.center() : null;
    final (double, double)? at =
        exif ?? (fix == null ? center : (fix.lat, fix.lon));
    if (!mounted) return;
    if (at == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.locationUnavailable)));
      return;
    }
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final callsign = widget.tak?.callsign ?? '';
    final stamp = '${two(now.hour)}${two(now.minute)}${two(now.second)}';
    final e = await showMarkerEditor(
      context,
      title: t.photoMarker,
      name: callsign.isEmpty ? 'P.$stamp' : '$callsign.P$stamp',
    );
    if (e == null) return;
    final m = await markers.add(
      name: e.name,
      affiliation: e.affiliation,
      lat: at.$1,
      lon: at.$2,
      remarks: e.remarks,
    );
    final saved = await _savePhoto(m.uid, path);
    unawaited(_showOnMap(at.$1, at.$2));
    if (!mounted || !saved) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          exif != null
              ? t.photoAtExif
              : fix != null
              ? t.photoAtMe
              : t.photoAtCrosshair,
        ),
      ),
    );
  }

  Future<void> _addMarkerAtCenter() async {
    final c = await _map?.center();
    if (c == null || !mounted) return;
    await _addMarker(c.$1, c.$2);
  }

  String _takStatus(AppLocalizations t, TakStatus s) => switch (s) {
    TakStatus.idle => t.takStatusIdle,
    TakStatus.connecting => t.takStatusConnecting,
    TakStatus.connected => t.takStatusConnected,
    TakStatus.retrying => t.takStatusRetrying,
  };

  Color _takColor(TakStatus s) => switch (s) {
    TakStatus.idle => NexTakColors.idle,
    TakStatus.connected => NexTakColors.ok,
    _ => NexTakColors.warn,
  };

  String _meshStatus(AppLocalizations t, MeshController m) => m.needsRegion
      ? t.meshNeedsRegionShort
      : switch (m.status) {
          MeshStatus.idle => t.meshStatusIdle,
          MeshStatus.connecting => t.meshStatusConnecting,
          MeshStatus.handshaking => t.meshStatusHandshaking,
          MeshStatus.ready => t.meshStatusReady,
          MeshStatus.reconnecting => t.meshStatusReconnecting,
        };

  Color _meshColor(MeshController m) => m.status == MeshStatus.idle
      ? NexTakColors.idle
      : m.active && !m.needsRegion
      ? NexTakColors.ok
      : NexTakColors.warn;

  /// 狀態列上的一兩個字：顏色之外也用文字說明連線狀態（色弱、強光下也看得懂）。
  String _linkShort(AppLocalizations t, Color c) => c == NexTakColors.ok
      ? t.linkShortOn
      : c == NexTakColors.idle
      ? t.linkShortOff
      : t.linkShortWait;

  void _openTak() => _open(TakServerPage(controller: widget.tak!));
  void _openLobby() => _open(
    LobbyPage(
      controller: widget.lobby!,
      room: widget.room!,
      onOpenRoom: _openRoom,
      mapStyle: widget.maps.store.selected.styleString(),
      onNavigate: widget.nav == null
          ? null
          : (lat, lon) => unawaited(
              widget.nav!.planTo(
                GeoPointDto(lat: lat, lon: lon),
                mode: TravelModeDto.drive,
              ),
            ),
    ),
  );
  void _openRoom({SessionInvite? invite}) => _open(
    RoomPage(
      controller: widget.room!,
      device: widget.device,
      lobby: widget.lobby,
      invite: invite,
    ),
  );
  void _openMesh() => _open(MeshPage(controller: widget.mesh!));

  /// 連線面板：TAK Server 與 Mesh 電台的狀態，點進各自的設定。
  Future<void> _showLinks() async {
    final tak = widget.tak;
    final mesh = widget.mesh;
    await showModalBottomSheet<void>(
      context: context,
      builder: (c) {
        final t = AppLocalizations.of(c);
        return SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([?tak, ?mesh]),
            builder: (c, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    t.navLinks,
                    style: Theme.of(c).textTheme.titleLarge,
                  ),
                ),
                if (widget.room != null)
                  LinkCard(
                    key: const Key('open-room-link'),
                    icon: Icons.meeting_room_outlined,
                    title: t.room,
                    status: tak?.inRoom ?? false
                        ? _takStatus(t, tak!.status)
                        : t.takStatusIdle,
                    color: tak?.inRoom ?? false
                        ? _takColor(tak!.status)
                        : NexTakColors.textDim,
                    onTap: () {
                      Navigator.pop(c);
                      _openRoom();
                    },
                  ),
                if (tak != null && !tak.inRoom)
                  LinkCard(
                    key: const Key('open-tak'),
                    icon: Icons.cloud_outlined,
                    title: t.takServer,
                    status: _takStatus(t, tak.status),
                    color: _takColor(tak.status),
                    onTap: () {
                      Navigator.pop(c);
                      _openTak();
                    },
                  ),
                if (mesh != null)
                  LinkCard(
                    key: const Key('open-mesh'),
                    icon: Icons.cell_tower,
                    title: t.meshRadio,
                    status: _meshStatus(t, mesh),
                    color: _meshColor(mesh),
                    onTap: () {
                      Navigator.pop(c);
                      _openMesh();
                    },
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Text(
                    t.linksNote,
                    style: Theme.of(c).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 導航面板：導航到準星位置、導航到自己的標記、導航設定。
  Future<void> _showNavSheet() async {
    final nav = widget.nav;
    if (nav == null) return;
    final t = AppLocalizations.of(context);
    final markers = [...?widget.markers?.markers];
    final choice = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                key: const Key('nav-center-drive'),
                leading: const Icon(Icons.directions_car),
                title: Text(t.navCenterDrive),
                onTap: () => Navigator.pop(c, TravelModeDto.drive),
              ),
              ListTile(
                key: const Key('nav-center-walk'),
                leading: const Icon(Icons.directions_walk),
                title: Text(t.navCenterWalk),
                onTap: () => Navigator.pop(c, TravelModeDto.walk),
              ),
              if (markers.isNotEmpty) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: Text(
                    t.navToMarker,
                    style: Theme.of(c).textTheme.titleSmall,
                  ),
                ),
                for (final m in markers)
                  ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(m.name),
                    onTap: () => Navigator.pop(c, m),
                  ),
              ],
              const Divider(),
              ListTile(
                key: const Key('open-nav-settings'),
                leading: const Icon(Icons.tune),
                title: Text(t.navSettingsAndData),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(c, 'settings'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  t.navLongPressHint,
                  style: Theme.of(c).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case final TravelModeDto mode:
        final center = await _map?.center();
        if (center == null) return;
        await nav.planTo(
          GeoPointDto(lat: center.$1, lon: center.$2),
          mode: mode,
        );
      case final MapMarkerDto m:
        await _chooseNavMode(m.lat, m.lon);
      case 'settings':
        _openNav();
    }
  }

  void _openSettings() => _open(
    SettingsPage(
      locale: widget.locale,
      updates: widget.updates,
      coreVersion: widget.core.coreVersion(),
      core: widget.core,
      mapCenter: () async => _map?.center(),
      wiper: widget.wiper,
      displaySettings: widget.displaySettings,
      importedAttributions: [
        for (final b in widget.maps.store.items)
          if (!b.builtIn && b.attribution != null) b.attribution!,
      ],
      links: [
        if (widget.tak != null)
          SettingsLink(
            key: const Key('settings-tak'),
            icon: Icons.cloud_outlined,
            title: AppLocalizations.of(context).takServer,
            onTap: _openTak,
          ),
        if (widget.mesh != null)
          SettingsLink(
            key: const Key('settings-mesh'),
            icon: Icons.cell_tower,
            title: AppLocalizations.of(context).meshRadio,
            onTap: _openMesh,
          ),
      ],
      maps: [
        SettingsLink(
          key: const Key('settings-basemaps'),
          icon: Icons.layers_outlined,
          title: AppLocalizations.of(context).basemaps,
          onTap: () => BasemapSheet.show(context, widget.maps.store),
        ),
        SettingsLink(
          key: const Key('settings-offline'),
          icon: Icons.download_for_offline_outlined,
          title: AppLocalizations.of(context).offlineMaps,
          onTap: _openOffline,
        ),
        if (widget.nav != null && widget.routingData != null)
          SettingsLink(
            key: const Key('settings-nav'),
            icon: Icons.alt_route,
            title: AppLocalizations.of(context).navSettingsAndData,
            onTap: _openNav,
          ),
      ],
    ),
  );

  /// 所有工具（ROADMAP 0.14）：依使用者設定常駐在工具列，其他收在「更多」。
  /// 新功能加在這裡，預設不常駐（使用者可自己加到工具列）。
  List<ToolDef> _tools(AppLocalizations t) {
    final updates = widget.updates;
    final tak = widget.tak;
    final mesh = widget.mesh;
    final chat = _chat;
    return [
      if (tak != null || mesh != null)
        ToolDef(
          id: 'links',
          group: ToolGroup.comms,
          key: const Key('open-links'),
          icon: Icons.hub_outlined,
          label: t.navLinks,
          color: (tak?.status == TakStatus.connected || (mesh?.active ?? false))
              ? NexTakColors.ok
              : null,
          onTap: _showLinks,
        ),
      if (widget.room != null)
        ToolDef(
          id: 'room',
          group: ToolGroup.comms,
          key: const Key('open-room'),
          icon: Icons.meeting_room_outlined,
          label: t.room,
          color: tak?.inRoom ?? false ? NexTakColors.ok : null,
          onTap: _openRoom,
        ),
      if (widget.lobby != null && widget.room != null)
        ToolDef(
          id: 'lobby',
          group: ToolGroup.comms,
          key: const Key('open-lobby'),
          icon: Icons.storefront_outlined,
          label: t.lobby,
          onTap: _openLobby,
        ),
      if (chat != null)
        ToolDef(
          id: 'chat',
          group: ToolGroup.comms,
          key: const Key('open-chat'),
          icon: Icons.chat_bubble_outline,
          label: t.chat,
          badge: chat.unreadTotal,
          onTap: _openChat,
        ),
      if (widget.markers != null)
        ToolDef(
          id: 'mark',
          group: ToolGroup.map,
          key: const Key('mark-center'),
          icon: Icons.add_location_alt,
          label: t.markAtCrosshair,
          primary: true,
          onTap: _addMarkerAtCenter,
        ),
      if (widget.nav != null && widget.routingData != null)
        ToolDef(
          id: 'nav',
          group: ToolGroup.map,
          key: const Key('open-nav'),
          icon: Icons.directions,
          label: t.navigation,
          onTap: _showNavSheet,
        ),
      if (widget.emergency case final em?)
        ToolDef(
          id: 'emergency',
          group: ToolGroup.comms,
          key: const Key('open-emergency'),
          icon: Icons.sos,
          label: t.emergency,
          color: em.active != null || em.incoming.isNotEmpty
              ? NexTakColors.danger
              : null,
          onTap: _openEmergency,
        ),
      if (widget.exercise case final ex?)
        ToolDef(
          id: 'exercise',
          group: ToolGroup.ops,
          key: const Key('open-exercise'),
          icon: Icons.sports,
          label: t.exercise,
          color: ex.joined ? NexTakColors.warn : null,
          onTap: () =>
              _open(ExercisePage(controller: ex, names: _contactNames)),
        ),
      ToolDef(
        id: 'search',
        group: ToolGroup.map,
        key: const Key('open-search'),
        icon: Icons.search,
        label: t.search,
        onTap: () => unawaited(_openSearch()),
      ),
      if (widget.coords != null)
        ToolDef(
          id: 'goto',
          group: ToolGroup.map,
          key: const Key('open-goto'),
          icon: Icons.travel_explore,
          label: t.gotoCoordinate,
          onTap: () => unawaited(_openCoords(focusInput: true)),
        ),
      if (widget.tracks case final tr?)
        ToolDef(
          id: 'tracks',
          group: ToolGroup.map,
          key: const Key('open-tracks'),
          icon: Icons.timeline,
          label: t.tracks,
          onTap: () => _open(
            TracksPage(
              controller: tr,
              selfName: widget.tak?.callsign ?? '',
              onBacktrack: widget.routePlans == null
                  ? null
                  : (track) => unawaited(_backtrack(track)),
            ),
          ),
        ),
      if (widget.geofences case final gf?)
        ToolDef(
          id: 'geofences',
          group: ToolGroup.map,
          key: const Key('open-geofences'),
          icon: Icons.fence,
          label: t.geofences,
          onTap: () => _open(
            GeofencePage(
              controller: gf,
              onShow: (f) => unawaited(
                _showOnMap(f.points.first.$1, f.points.first.$2, zoom: 15),
              ),
            ),
          ),
        ),
      if (widget.shapes case final sc?)
        ToolDef(
          id: 'shapes',
          group: ToolGroup.map,
          key: const Key('open-shapes'),
          icon: Icons.draw_outlined,
          label: t.shapes,
          onTap: () => _open(
            ShapesPage(
              controller: sc,
              onShow: (s) => unawaited(
                _showOnMap(s.points.first.lat, s.points.first.lon, zoom: 15),
              ),
            ),
          ),
        ),
      if (widget.displaySettings case final ds?)
        ToolDef(
          id: 'night-mode',
          group: ToolGroup.system,
          key: const Key('toggle-night-mode'),
          icon: ds.nightMode ? Icons.nightlight : Icons.nightlight_outlined,
          label: t.nightMode,
          color: ds.nightMode ? NexTakColors.ok : null,
          onTap: () => unawaited(ds.setNightMode(!ds.nightMode)),
        ),
      if (widget.aar case final aar?)
        ToolDef(
          id: 'aar',
          group: ToolGroup.ops,
          key: const Key('open-aar'),
          icon: Icons.history,
          label: t.aar,
          dot: aar.recording,
          onTap: () => _open(
            AarPage(
              recorder: aar,
              mapStyle: widget.maps.store.selected.styleString(),
            ),
          ),
        ),
      if (widget.tak != null || widget.mesh != null)
        ToolDef(
          id: 'roster',
          group: ToolGroup.comms,
          key: const Key('open-roster'),
          icon: Icons.groups_outlined,
          label: t.roster,
          onTap: () => unawaited(_openRoster()),
        ),
      if (_chat case final chat?)
        ToolDef(
          id: 'quick-status',
          group: ToolGroup.comms,
          key: const Key('open-quick-status'),
          icon: Icons.flag_outlined,
          label: t.quickStatus,
          onTap: () => unawaited(QuickStatusSheet.show(context, chat)),
        ),
      if (_chat case final chat?)
        ToolDef(
          id: 'roll-call',
          group: ToolGroup.comms,
          key: const Key('open-roll-call'),
          icon: Icons.how_to_reg_outlined,
          label: t.rollCall,
          onTap: () => _open(RollCallPage(chat: chat)),
        ),
      if (widget.routePlans case final rp?)
        ToolDef(
          id: 'routes',
          group: ToolGroup.map,
          key: const Key('open-routes'),
          icon: Icons.route_outlined,
          label: t.routePlans,
          onTap: () => _open(
            RoutesPage(
              controller: rp,
              canShare: _canShareRoutes,
              onAction: _routePlanAction,
            ),
          ),
        ),
      if (widget.casualties case final cc?)
        ToolDef(
          id: 'casualty',
          group: ToolGroup.comms,
          key: const Key('open-casualty'),
          icon: Icons.personal_injury_outlined,
          label: t.casualty,
          dot: cc.received.isNotEmpty,
          onTap: () => unawaited(_openCasualties(cc)),
        ),
      if (widget.markers != null && widget.photos != null)
        ToolDef(
          id: 'photo-marker',
          group: ToolGroup.map,
          key: const Key('open-photo-marker'),
          icon: Icons.add_a_photo_outlined,
          label: t.photoMarker,
          onTap: () => unawaited(_addPhotoMarker()),
        ),
      if ((widget.markers, widget.workDir) case (final mk?, final dir?))
        ToolDef(
          id: 'datapackage',
          group: ToolGroup.map,
          key: const Key('open-datapackage'),
          icon: Icons.archive_outlined,
          label: t.dataPackage,
          onTap: () => _open(
            DataPackagePage(
              markers: mk,
              shapes: widget.shapes,
              routes: widget.routePlans,
              workDir: dir,
            ),
          ),
        ),
      ToolDef(
        id: 'offline',
        group: ToolGroup.map,
        key: const Key('open-offline'),
        icon: Icons.download_for_offline_outlined,
        label: t.offlineMaps,
        onTap: _openOffline,
      ),
      if (updates != null)
        ToolDef(
          id: 'about',
          group: ToolGroup.system,
          key: const Key('more-about'),
          icon: Icons.system_update_outlined,
          label: t.aboutAndUpdates,
          dot: updates.hasUpdate,
          onTap: () => _open(
            AboutUpdatePage(
              controller: updates,
              coreVersion: widget.core.coreVersion(),
            ),
          ),
        ),
      ToolDef(
        id: 'settings',
        group: ToolGroup.system,
        key: const Key('open-settings'),
        icon: Icons.settings_outlined,
        label: t.settings,
        onTap: _openSettings,
      ),
    ];
  }

  DockItem _dockItem(ToolDef x) => DockItem(
    key: x.key,
    icon: x.icon,
    label: x.label,
    onTap: x.onTap,
    badge: x.badge,
    dot: x.dot,
    color: x.color,
    primary: x.primary,
  );

  /// 「更多」：收在裡面的工具有未讀、提醒或警報時，按鈕也標示出來。
  DockItem _moreItem(AppLocalizations t) {
    final rest = splitTools(_tools(t), _toolbarIds).rest;
    return DockItem(
      key: const Key('open-more'),
      // 工具列在上方時與 ATAK 相同用三條線；在底部時用九宮格。
      icon: _landscape || !(widget.displaySettings?.toolbarAtBottom ?? false)
          ? Icons.menu
          : Icons.apps,
      label: t.navMore,
      dot:
          (widget.updates?.hasUpdate ?? false) ||
          rest.any((x) => x.badge > 0 || x.dot),
      color: rest.any((x) => x.color == NexTakColors.danger)
          ? NexTakColors.danger
          : null,
      onTap: () => unawaited(_showMore()),
    );
  }

  /// 工具的徽章、顏色會變的來源（工具列與「更多」面板跟著更新）。
  Listenable get _toolListen => Listenable.merge([
    ?widget.tak,
    ?widget.mesh,
    ?widget.exercise,
    ?widget.emergency,
    ?_chat,
    ?widget.updates,
    ?widget.displaySettings,
    ?widget.aar,
    ?widget.casualties,
  ]);

  List<String> get _toolbarIds =>
      widget.displaySettings?.toolbar ?? DisplaySettings.defaultToolbar;

  /// 手機橫拿（高度屬 Material 的 compact，< 480dp）：工具列移到右上、面板在右側。
  /// 平板橫放高度夠，維持底部工具列。
  static bool isCompactLandscape(Size s) =>
      s.width > s.height && s.height < 480;

  bool get _landscape => isCompactLandscape(MediaQuery.sizeOf(context));

  /// 「更多」：沒有常駐的工具，一律大圖示；鉛筆圖示自訂工具列。
  /// 橫式開在右側面板（不蓋住整個地圖），直式從下方滑出。
  Future<void> _showMore() async {
    final t = AppLocalizations.of(context);
    Widget grid(BuildContext c, void Function(VoidCallback) go) =>
        ListenableBuilder(
          listenable: _toolListen,
          builder: (context, _) {
            final rest = splitTools(_tools(t), _toolbarIds).rest;
            Widget tile(ToolDef tool) => ToolTile(
              key: tool.key,
              icon: tool.icon,
              label: tool.label,
              dot: tool.dot || tool.badge > 0,
              color: tool.color,
              onTap: () => go(tool.onTap),
            );
            final edit = widget.displaySettings == null
                ? null
                : ToolTile(
                    key: const Key('toolbar-edit'),
                    icon: Icons.edit_outlined,
                    label: t.toolbarEdit,
                    onTap: () => go(
                      () => _open(
                        ToolbarEditPage(
                          settings: widget.displaySettings!,
                          tools: _tools(t),
                        ),
                      ),
                    ),
                  );
            // 依用途分段，每段有標題；空的段落不顯示。
            final sections = [
              for (final g in ToolGroup.values)
                (
                  g,
                  [
                    for (final x in rest)
                      if (x.group == g) tile(x),
                    if (g == ToolGroup.system) ?edit,
                  ],
                ),
            ];
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (g, tiles) in sections)
                    if (tiles.isNotEmpty) ...[
                      SectionLabel(
                        toolGroupLabel(t, g),
                        key: Key('tool-group-${g.name}'),
                      ),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        // 固定格高，窄的側邊面板與直式下方面板都不會擠壓文字。
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 140,
                              mainAxisExtent: 120,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                            ),
                        children: tiles,
                      ),
                    ],
                ],
              ),
            );
          },
        );
    if (_landscape) {
      _openPanel(
        'more',
        (c) => Scaffold(
          appBar: AppBar(
            title: Text(t.navMore),
            automaticallyImplyLeading: false,
          ),
          body: SingleChildScrollView(
            child: grid(c, (f) {
              _closePanel();
              f();
            }),
          ),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: grid(c, (f) {
            Navigator.pop(c);
            f();
          }),
        ),
      ),
    );
  }

  /// 底部自身資訊列（ATAK 位置，ROADMAP 0.17）。
  Widget _selfInfoBar(AppLocalizations t) {
    final tak = widget.tak;
    final f = _fix;
    String n(double v) => v.round().toString();
    return SelfInfoBar(
      key: const Key('self-info-bar'),
      callsign: tak?.callsign ?? '',
      teamColor: tak?.settings == null
          ? null
          : _hexColor(teamColorHex(tak!.settings!.team)),
      chips: _statusChips(t),
      onStatusTap: tak == null && widget.mesh == null ? null : _showLinks,
      position: f == null
          ? null
          : _coordText((f.lat, f.lon)) ??
                '${f.lat.toStringAsFixed(5)}, ${f.lon.toStringAsFixed(5)}',
      noFixText: t.noGpsFix,
      onPositionTap: () => unawaited(_centerOnMe()),
      readouts: [
        if (f?.altitudeM case final a?)
          InfoReadout(const Key('self-alt'), t.altitudeM(n(a))),
        if (_heading case final h?)
          InfoReadout(const Key('self-heading'), t.headingTrue(n(h % 360))),
        if (f?.speedMps case final v?)
          InfoReadout(const Key('self-speed'), t.speedKmh(n(v * 3.6))),
        if (f?.accuracyM case final a?)
          InfoReadout(const Key('self-acc'), t.accuracyM(n(a))),
      ],
    );
  }

  List<Widget> _statusChips(AppLocalizations t) => [
    if (widget.emergency?.active case final kind?)
      StatusChip(
        key: const Key('status-emergency'),
        icon: Icons.sos,
        label: emergencyLabel(t, kind),
        color: NexTakColors.danger,
      ),
    if (widget.tak case final tak?)
      StatusChip(
        key: const Key('status-tak'),
        icon: switch (tak.status) {
          TakStatus.idle => Icons.cloud_off,
          TakStatus.connected => Icons.cloud_done,
          _ => Icons.cloud_sync,
        },
        // 房間裡顯示自己的陣營，換邊時一眼就看得到。
        label: tak.inRoom
            ? tak.room == null
                  ? '${t.room} ${_linkShort(t, _takColor(tak.status))}'
                  : roomSideLabel(t, tak.room!)
            : 'TAK ${_linkShort(t, _takColor(tak.status))}',
        color: _takColor(tak.status),
      ),
    if (widget.mesh case final mesh?)
      StatusChip(
        key: const Key('status-mesh'),
        icon: Icons.cell_tower,
        label: mesh.needsRegion
            ? 'Mesh ${t.linkShortSetup}'
            : 'Mesh ${_linkShort(t, _meshColor(mesh))}',
        color: _meshColor(mesh),
      ),
    if (_statusTracker?.mine case final s?)
      StatusChip(
        key: const Key('status-quick'),
        icon: quickStatusIcon(s),
        label: quickStatusLabel(t, s),
        color: quickStatusColor(s),
      ),
    if (widget.exercise case final ex? when ex.joined)
      StatusChip(
        key: const Key('status-exercise'),
        icon: Icons.sports,
        label: casualtyLabel(t, ex.state),
        color: ex.state == CasualtyStateDto.alive
            ? NexTakColors.ok
            : NexTakColors.danger,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final tak = widget.tak;
    final mesh = widget.mesh;
    final chat = _chat;
    final status = Listenable.merge([
      ?tak,
      ?mesh,
      ?widget.exercise,
      ?widget.emergency,
    ]);
    final size = MediaQuery.sizeOf(context);
    final landscape = isCompactLandscape(size);
    // 橫式面板在右側約 4 成寬；直式在下方約一半高。
    final panelWidth = (size.width * 0.42).clamp(320.0, 480.0);
    // 橫式沒有底部列，貼邊的控制項要避開系統導覽列與瀏海。
    final pad = MediaQuery.paddingOf(context);
    // 底部永遠有自身資訊列（ROADMAP 0.17），系統導覽列由它避開。
    const bottomInset = 0.0;
    // 工具列（ATAK 位置）：橫式一律右上；直式預設右上，可改放底部（單手）。
    final toolbarTop =
        landscape || !(widget.displaySettings?.toolbarAtBottom ?? false);
    final toolCells = splitTools(_tools(t), _toolbarIds).pinned.length + 1;
    // 左上指北針佔 12＋56＋12，工具列用剩下的寬度。
    final cellWidth = toolbarCellWidth(
      size.width - pad.horizontal - 92,
      toolCells,
    );
    final toolbarWidth = toolCells * cellWidth + 8;
    // 左上指北針右邊開始放導航卡等資訊；直式工具列在上方時改從工具列下方開始。
    final infoTop = !landscape && toolbarTop ? 86.0 : 8.0;
    // 左邊留給指北針與定位、縮放鈕。
    const infoLeft = 80.0;
    final toolListen = _toolListen;
    final bottomPanelList = [
      _viewshedPanel(t),
      _exposurePanel(t),
      _shapePanel(t) ?? _fencePanel(t) ?? _measurePanel(t),
    ].nonNulls.toList();
    final bottomPanels = bottomPanelList.isNotEmpty;
    final scaffold = Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            // 拖曳地圖時離開跟隨模式（不攔截手勢，只觀察）。
            child: Listener(
              onPointerDown: _onMapPointerDown,
              onPointerMove: _onMapPointerMove,
              onPointerUp: _onMapPointerUp,
              onPointerCancel: _onMapPointerUp,
              child: ListenableBuilder(
                listenable: widget.maps.store,
                builder: (context, _) => NexTakMap(
                  style: widget.maps.store.selected.styleString(),
                  onReady: (c) {
                    _map = c;
                    final f = _fix;
                    if (f != null && !_centered) {
                      _centered = true;
                      unawaited(c.moveTo(f.lat, f.lon, zoom: 15));
                    }
                    _syncUnits();
                  },
                  onUnitTap: _onUnitTap,
                  onLongPress: _onLongPress,
                  onIdle: () => unawaited(_updateCenter()),
                  onTiltChanged: (v) {
                    if (mounted && v != _tilted) setState(() => _tilted = v);
                  },
                  rotateAndTilt: !_areaSelect,
                  onCamera: (c) {
                    if (mounted) setState(() => _camera = c);
                  },
                  onRouteTap: _onRouteTap,
                ),
              ),
            ),
          ),
          if (widget.displaySettings case final ds?)
            Positioned.fill(
              child: ListenableBuilder(
                listenable: ds,
                builder: (context, _) => ds.nightMode
                    ? const NightMapOverlay()
                    : const SizedBox.shrink(),
              ),
            ),
          if (widget.markers != null ||
              _measure.from != null ||
              _fenceDraft != null ||
              _shapeDraft != null)
            const Crosshair(),
          Positioned(
            top: pad.top + infoTop,
            left: pad.left + infoLeft - 12,
            // 橫式時導航卡等只佔左半，右上留給工具列。
            width: landscape
                ? math.max(
                    200.0,
                    math.min(
                      size.width * 0.5,
                      size.width -
                          pad.horizontal -
                          toolbarWidth -
                          infoLeft -
                          24,
                    ),
                  )
                : size.width - pad.horizontal - infoLeft + 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.nav case final nav?)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(NexTakRadius.m),
                      child: NavPanel(controller: nav),
                    ),
                  ),
                if (widget.emergency case final em?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(NexTakRadius.m),
                      child: EmergencyBanner(
                        controller: em,
                        onTap: (a) =>
                            unawaited(_showOnMap(a.lat, a.lon, zoom: 16)),
                      ),
                    ),
                  ),
                if (widget.nav case final nav?)
                  // 步行看方位用的方向箭頭（導航中、使用者開啟時）；放在最下面，開關時不推動狀態列。
                  ListenableBuilder(
                    listenable: nav,
                    builder: (context, _) =>
                        nav.phase == NavPhase.navigating && nav.settings.pointer
                        ? Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(0, 8, 12, 0),
                              child: NavPointer(
                                controller: nav,
                                heading: widget.heading,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                if (widget.routePlans case final rp?)
                  // 沿路線前進（含沿軌跡返回）：指向下一個檢查點（ROADMAP 1.38）。
                  ListenableBuilder(
                    listenable: Listenable.merge([rp, ?widget.nav]),
                    builder: (context, _) =>
                        rp.followingUid == null || (widget.nav?.active ?? false)
                        ? const SizedBox.shrink()
                        : Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(0, 8, 12, 0),
                              child: DirectionPointer(
                                keyPrefix: 'route-pointer',
                                listenable: Listenable.merge([
                                  rp,
                                  _ownFixChanged,
                                  ?widget.tak,
                                  ?widget.mesh,
                                ]),
                                heading: widget.heading,
                                from: () => switch (_fix) {
                                  final f? => (f.lat, f.lon),
                                  null => null,
                                },
                                target: () => rp.nextTarget,
                                caption: () => t.routeGuideCaption(
                                  rp.nextCheckpoint,
                                  rp.checkpointCount,
                                  switch (rp.followingUid) {
                                    final uid? => rp.byUid(uid)?.name ?? '',
                                    null => '',
                                  },
                                ),
                                onClose: () => rp.follow(null),
                              ),
                            ),
                          ),
                  ),
              ],
            ),
          ),
          // 左上指北針（ATAK 位置）：永遠顯示，地圖轉動時指針跟著轉，按下轉回北朝上。
          Positioned(
            top: pad.top + 8,
            left: pad.left + 12,
            child: CompassButton(
              key: const Key('north-up'),
              bearing: _mapBearing,
              rotated:
                  _follow == FollowMode.heading ||
                  angleDiff(_mapBearing, 0) > 1,
              tooltip: t.northUpTip,
              onPressed: () => unawaited(_northUp()),
            ),
          ),
          // 左側中段：定位跟隨與縮放（ATAK 位置），拇指好按。
          // 量測、畫圖等面板開著時收起（面板佔用左下，雙指仍可縮放）。
          if (!_areaSelect && !bottomPanels)
            Positioned(
              left: pad.left + 12,
              top: pad.top + 76,
              bottom: 8,
              child: Align(
                alignment: landscape ? Alignment.topCenter : Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MapButton(
                      key: const Key('locate-me'),
                      icon: switch (_follow) {
                        FollowMode.free => Icons.location_searching,
                        FollowMode.follow => Icons.my_location,
                        FollowMode.heading => Icons.explore,
                      },
                      label: switch (_follow) {
                        FollowMode.free => t.mapBtnLocate,
                        FollowMode.follow => t.mapBtnFollow,
                        FollowMode.heading => t.mapBtnHeading,
                      },
                      tooltip: switch (_follow) {
                        FollowMode.free => t.locateMe,
                        FollowMode.follow => t.followTip,
                        FollowMode.heading => t.headingTip,
                      },
                      color: _follow == FollowMode.free
                          ? null
                          : NexTakColors.ok,
                      onPressed: () => unawaited(_locateMe()),
                    ),
                    const SizedBox(height: 12),
                    ZoomPill(
                      zoomInTip: t.zoomIn,
                      zoomOutTip: t.zoomOut,
                      onZoomIn: () => unawaited(_map?.zoomBy(1)),
                      onZoomOut: () => unawaited(_map?.zoomBy(-1)),
                    ),
                  ],
                ),
              ),
            ),
          // 可視範圍與路線暴露面板疊在畫圖／圍籬／量測面板上方，依實際高度往上排，
          // 量測或畫圖時仍看得到進度與「清除」。
          if (bottomPanelList case final panels when panels.isNotEmpty)
            Positioned(
              left: 12 + pad.left,
              right:
                  (landscape && _panel != null ? panelWidth + 24 : 84) +
                  pad.right,
              bottom: 104 + bottomInset,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, p) in panels.indexed) ...[
                    if (i > 0) const SizedBox(height: 8),
                    p,
                  ],
                ],
              ),
            ),
          if (_camera != null || (widget.coords != null && _center != null))
            // 留出左下角給地圖的 logo 與圖資標示（i）按鈕；在左側定位、縮放鈕的右邊。
            Positioned(
              left: 80 + pad.left,
              bottom: 56 + bottomInset,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_camera case final c?)
                    ScaleBar(
                      key: const Key('scale-bar'),
                      lat: c.lat,
                      zoom: c.zoom,
                    ),
                  if (_camera != null &&
                      widget.coords != null &&
                      _center != null)
                    const SizedBox(height: 6),
                  if (widget.coords != null && _center != null)
                    ListenableBuilder(
                      listenable: widget.displaySettings ?? _noListen,
                      builder: (context, _) => Material(
                        color: NexTakColors.hud,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(NexTakRadius.m),
                          side: const BorderSide(color: NexTakColors.hudBorder),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const Key('center-coord'),
                          onTap: () => unawaited(_openCoords()),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            child: Text(
                              _coordText(_center!) ?? '',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(letterSpacing: 0.8),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          // 框選範圍時隱藏地圖按鈕與工具列，免得轉動或傾斜地圖讓範圍對不上。
          if (!_areaSelect)
            Positioned(
              right:
                  (landscape && _panel != null ? panelWidth + 24 : 12) +
                  pad.right,
              bottom: 16 + bottomInset,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MapButtonGroup(
                    children: [
                      ListenableBuilder(
                        listenable: widget.displaySettings ?? _noListen,
                        builder: (context, _) => MapButton(
                          key: const Key('open-basemaps'),
                          icon: Icons.layers_outlined,
                          label: t.mapBtnLayers,
                          tooltip: t.basemaps,
                          // 有隱藏的圖層時按鈕變色，提醒地圖上不是全部。
                          color:
                              (widget
                                      .displaySettings
                                      ?.hiddenLayers
                                      .isNotEmpty ??
                                  false)
                              ? NexTakColors.warn
                              : null,
                          onPressed: () => BasemapSheet.show(
                            context,
                            widget.maps.store,
                            display: widget.displaySettings,
                          ),
                        ),
                      ),
                      MapButton(
                        key: const Key('toggle-3d'),
                        icon: Icons.view_in_ar,
                        label: _tilted ? '2D' : '3D',
                        tooltip: _tilted ? t.view2d : t.view3d,
                        color: _tilted ? NexTakColors.ok : null,
                        onPressed: () => unawaited(_toggle3d()),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (toolbarTop && !_areaSelect)
            Positioned(
              top: pad.top + 8,
              right: 12 + pad.right,
              child: ListenableBuilder(
                listenable: toolListen,
                builder: (context, _) {
                  final pinned = splitTools(_tools(t), _toolbarIds).pinned;
                  return TopToolbar(
                    key: const Key('top-toolbar'),
                    cellWidth: cellWidth,
                    items: [for (final x in pinned) _dockItem(x)],
                    more: _moreItem(t),
                    selected: switch (_panel?.id) {
                      'chat' => const Key('open-chat'),
                      'more' => const Key('open-more'),
                      _ => null,
                    },
                  );
                },
              ),
            ),
          if (_panel case final panel?)
            Positioned(
              key: ValueKey('panel-${panel.id}'),
              top: landscape ? pad.top + 88 : null,
              right: (landscape ? 12 : 8) + pad.right,
              left: landscape ? null : 8 + pad.left,
              bottom: 8 + bottomInset,
              width: landscape ? panelWidth : null,
              height: landscape ? null : size.height * 0.55,
              child: SidePanel(
                navigatorKey: _panelNav,
                root: panel.root,
                settings: widget.displaySettings,
                onClose: _closePanel,
                onExpand: panel.id == 'chat' && chat != null
                    ? () {
                        _closePanel();
                        _open(
                          ChatListPage(controller: chat, tools: _chatTools),
                        );
                      }
                    : null,
              ),
            ),
          if (_radial != null) Positioned.fill(child: _radialMenu(t)),
          if (_areaSelect)
            Positioned.fill(
              child: AreaSelector(
                onCancel: () => setState(() => _areaSelect = false),
                onNext: (f) => unawaited(_finishAreaSelect(f)),
              ),
            ),
        ],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: Listenable.merge([
          toolListen,
          status,
          _ownFixChanged,
          ?widget.nav,
          ?_statusTracker,
        ]),
        builder: (context, _) {
          final pinned = splitTools(_tools(t), _toolbarIds).pinned;
          final bar = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _selfInfoBar(t),
              if (!toolbarTop && !_areaSelect)
                BottomDock(
                  items: [for (final x in pinned) _dockItem(x)],
                  more: _moreItem(t),
                )
              else
                SizedBox(height: MediaQuery.paddingOf(context).bottom),
            ],
          );
          // 圓形選單開著時底部列也蓋上遮罩，點一下關閉選單。
          if (_radial == null) return bar;
          return Stack(
            children: [
              bar,
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _dismissRadial,
                  child: const ColoredBox(color: Color(0x33000000)),
                ),
              ),
            ],
          );
        },
      ),
    );
    final ex = widget.exercise;
    final body = AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      // 返回鍵：面板內有上一頁先回上一頁，否則關掉面板。
      child: PopScope(
        canPop: _panel == null && _radial == null && !_areaSelect,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_radial != null || _areaSelect) {
            setState(() {
              _radial = null;
              _areaSelect = false;
            });
            return;
          }
          final nav = _panelNav.currentState;
          if (nav != null && nav.canPop()) {
            nav.pop();
          } else {
            _closePanel();
          }
        },
        child: scaffold,
      ),
    );
    if (ex == null) return body;
    // 倒地、救援中、陣亡時蓋住整個畫面，不能關閉。
    return ListenableBuilder(
      listenable: ex,
      builder: (context, child) => Stack(
        children: [
          child!,
          if (ex.joined && ex.state != CasualtyStateDto.alive)
            Positioned.fill(child: DownedOverlay(controller: ex)),
        ],
      ),
      child: body,
    );
  }
}

Color? _hexColor(String? hex) =>
    hex == null ? null : Color(int.parse('FF${hex.substring(1)}', radix: 16));
