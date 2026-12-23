import 'dart:async';

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'background/alerts.dart';
import 'background/link_service.dart';
import 'chat/chat_archive.dart';
import 'chat/chat_tools.dart';
import 'core/core_bridge.dart';
import 'emergency/emergency_controller.dart';
import 'exercise/exercise_controller.dart';
import 'home_page.dart';
import 'l10n/app_localizations.dart';
import 'l10n/locale.dart';
import 'map/map_services.dart';
import 'map/share_inbox.dart';
import 'casualty/casualty_controller.dart';
import 'markers/marker_controller.dart';
import 'map/range_rings.dart';
import 'routes/route_plan_controller.dart';
import 'terrain/terrain_service.dart';
import 'aar/aar_recorder.dart';
import 'shapes/shape_controller.dart';
import 'markers/photo_source.dart';
import 'mesh/mesh_bridge.dart';
import 'mesh/mesh_controller.dart';
import 'mesh/mesh_link.dart';
import 'mesh/mesh_settings.dart';
import 'lobby/lobby_controller.dart';
import 'nav/heading.dart';
import 'room/device_status.dart';
import 'room/room_controller.dart';
import 'room/room_store.dart';
import 'room/venue_api.dart';
import 'nav/nav_controller.dart';
import 'nav/nav_settings.dart';
import 'nav/route_bridge.dart';
import 'nav/routing_data.dart';
import 'nav/routing_service.dart';
import 'nav/voice.dart';
import 'src/rust/frb_generated.dart';
import 'settings/wipe.dart';
import 'geofence/geofence_controller.dart';
import 'tracks/track_controller.dart';
import 'map/coords.dart';
import 'tak/location_source.dart';
import 'tak/tak_bridge.dart';
import 'tak/tak_controller.dart';
import 'tak/tak_settings.dart';
import 'tak/team.dart';
import 'ui/night_mode.dart';
import 'ui/theme.dart';
import 'ui/display_settings.dart';
import 'update/update_controller.dart';
import 'update/update_platform.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final maps = await MapServices.create();
  final support = await getApplicationSupportDirectory();
  // 介面語言（ADR-017）：跟隨系統或使用者在設定頁固定的語言。
  final locale = LocaleController(
    rootDir: Directory('${support.path}/${AppDataDirs.ui}'),
  );
  await locale.init();
  // 過期單位保留時間（ROADMAP 1.8）。
  final displaySettings = DisplaySettings(
    rootDir: Directory('${support.path}/${AppDataDirs.ui}'),
  );
  await displaySettings.init();
  final device = platformDeviceStatus();
  final chatDir = Directory('${support.path}/${AppDataDirs.chat}');
  final tak = TakController(
    bridge: const RustTakBridge(),
    settingsStore: TakSettingsStore(
      rootDir: Directory('${support.path}/${AppDataDirs.tak}'),
      secrets: const SecureSecretStore(),
    ),
    location: const DeviceLocationSource(),
    keepStale: () => displaySettings.keepStale,
    archive: ChatArchive(chatDir),
    readBattery: device.battery,
  );
  await tak.init();
  // Meshtastic 與 TAK Server 共用 uid 與呼號，ATAK 端看到的是同一個人。
  final mesh = MeshController(
    bridge: const RustMeshBridge(),
    link: BleMeshLink(),
    location: const DeviceLocationSource(),
    settingsStore: MeshSettingsStore(
      rootDir: Directory('${support.path}/${AppDataDirs.mesh}'),
    ),
    keepStale: () => displaySettings.keepStale,
    identity: () async {
      final uid = await tak.settingsStore.uid();
      final s = tak.settings;
      final callsign = s?.callsign ?? '';
      return MeshIdentity(
        uid: uid,
        callsign: callsign.isEmpty ? uid : callsign,
        team: s?.team ?? defaultTeam,
        role: s?.role ?? defaultRole,
      );
    },
  );
  await mesh.init();
  // 自己放的地圖標記：存在本機，分享給 TAK Server 與 Mesh 上的隊友，重新連上時補送。
  final markers = MarkerController(
    rootDir: Directory('${support.path}/${AppDataDirs.markers}'),
    identity: () async {
      final uid = await tak.ownUid();
      final callsign = tak.callsign;
      return (uid: uid, callsign: callsign.isEmpty ? uid : callsign);
    },
    sharers: [tak.markerSharer, mesh.markerSharer],
  );
  await markers.init();
  // 演練「倒地與救援」（ADR-025）：狀態存在本機，事件經 TAK Server 與 Mesh 傳送。
  final exercise = ExerciseController(
    rootDir: Directory('${support.path}/${AppDataDirs.exercise}'),
    identity: tak.ownUid,
    crypto: const RustExerciseCrypto(),
    links: [tak.exerciseLink, mesh.exerciseLink],
  );
  await exercise.init();
  // 移動軌跡（ROADMAP 1.7）：自己的軌跡存檔，隊友的只在記憶體。
  final tracks = TrackController(
    rootDir: Directory('${support.path}/${AppDataDirs.tracks}'),
  );
  await tracks.init();
  // 電子圍籬（ROADMAP 1.11）。
  final geofences = GeofenceController(
    rootDir: Directory('${support.path}/${AppDataDirs.geofences}'),
  );
  await geofences.init();
  // 傷患回報（ADR-012）：MIST、9-Line 經 TAK 聊天（多行）與 Mesh（精簡格式）。
  final casualties = CasualtyController(
    rootDir: Directory('${support.path}/${AppDataDirs.casualty}'),
    bridge: const RustCasualtyBridge(),
    tak: tak,
    mesh: mesh,
  );
  await casualties.init();
  // 繪圖（ROADMAP 1.14）：自己的圖形存檔並分享，隊友的圖形只在記憶體。
  final shapes = ShapeController(
    rootDir: Directory('${support.path}/${AppDataDirs.shapes}'),
    identity: () async {
      final uid = await tak.ownUid();
      final callsign = tak.callsign;
      return (uid: uid, callsign: callsign.isEmpty ? uid : callsign);
    },
    links: [tak.shapeLink, mesh.shapeLink],
  );
  await shapes.init();
  tak.onIdentityChanged = () {
    tracks.clearTeam();
    unawaited(exercise.refreshIdentity());
    unawaited(shapes.refreshIdentity());
  };
  // 房間（ROADMAP 2.7、2.9）：掃碼或邀請入場、自行開場，重開 App 自動回到房間。
  final room = RoomController(
    tak: tak,
    api: HttpVenueApi(),
    store: RoomStore(
      rootDir: Directory('${support.path}/${AppDataDirs.room}'),
      secrets: const SecureSecretStore(),
    ),
    mediaDir: Directory('${chatDir.path}/media'),
    meshActive: () => mesh.connectedOrTrying,
  );
  await room.init();
  final lobby = LobbyController(
    rootDir: Directory('${support.path}/${AppDataDirs.room}'),
    secrets: const SecureSecretStore(),
  );
  await lobby.init();
  // 範圍環與靶心（ROADMAP 1.15）：只在本機。
  final rangeRings = RangeRingController(
    rootDir: Directory('${support.path}/${AppDataDirs.shapes}'),
  );
  await rangeRings.init();
  // 規劃路線（ROADMAP 1.18）：存檔，可分享與打包進資料包。
  final routePlans = RoutePlanController(
    rootDir: Directory('${support.path}/${AppDataDirs.routes}'),
    identity: () async {
      final uid = await tak.ownUid();
      final callsign = tak.callsign;
      return (uid: uid, callsign: callsign.isEmpty ? uid : callsign);
    },
    sharers: [tak.routeSharer, mesh.routeSharer],
    links: Listenable.merge([tak, mesh]),
    simplify: const RustRouteBridge().simplify,
  );
  await routePlans.init();
  // 行動後檢討記錄（ROADMAP 1.21）：只存在本機。
  final aar = AarRecorder(
    rootDir: Directory('${support.path}/${AppDataDirs.aar}'),
  );
  await aar.init();
  // 通視分析（ROADMAP 1.24）：高程圖磚快取。
  final terrain = TerrainService(
    rootDir: Directory('${support.path}/${AppDataDirs.terrain}'),
  );
  AlertCenter? alerts;
  // 緊急求救（ADR-027）：與 ATAK 相同的警報 CoT，經 TAK Server 與 Mesh 傳送；收到時震動。
  final emergency = EmergencyController(
    rootDir: Directory('${support.path}/${AppDataDirs.emergency}'),
    identity: () async {
      final uid = await tak.ownUid();
      final callsign = tak.callsign;
      return (uid: uid, callsign: callsign.isEmpty ? uid : callsign);
    },
    position: () {
      final f =
          (tak.active ? tak.fix : null) ?? (mesh.active ? mesh.fix : null);
      return f == null ? null : (lat: f.lat, lon: f.lon);
    },
    links: [tak.emergencyLink, mesh.emergencyLink],
    onIncoming: (a) {
      unawaited(HapticFeedback.vibrate());
      alerts?.onEmergency(a);
    },
  );
  // App 不在前景時發系統通知：緊急求救、電子圍籬、聊天（ROADMAP 1.17）。
  alerts = AlertCenter(
    notifier: platformAlertNotifier(locale.strings),
    strings: locale.strings,
    emergency: emergency,
  )..attachLifecycle();
  tak.onIncomingMessage = alerts.onChat;
  mesh.onIncomingMessage = alerts.onChat;
  tak.onJoinRequest = alerts.onJoinRequest;
  geofences.onEvent = alerts.onFence;
  await emergency.init();
  // 導航：離線道路資料、線上／離線算路、分享路線給 TAK Server 與 Mesh 上的隊友（ADR-023）。
  const routeBridge = RustRouteBridge();
  final routingData = RoutingDataController(
    rootDir: Directory('${support.path}/${AppDataDirs.routing}'),
    bridge: routeBridge,
  );
  await routingData.init();
  final nav = NavController(
    routing: RoutingService(bridge: routeBridge, data: routingData),
    bridge: routeBridge,
    location: const DeviceLocationSource(),
    settingsStore: NavSettingsStore(
      rootDir: Directory('${support.path}/${AppDataDirs.nav}'),
    ),
    identity: () async {
      final uid = await tak.ownUid();
      final callsign = tak.callsign;
      return NavIdentity(uid: uid, callsign: callsign.isEmpty ? uid : callsign);
    },
    strings: locale.strings,
    sharers: [tak.routeSharer, mesh.routeSharer],
    voice: SystemVoicePrompter(),
  );
  await nav.init();
  // App 內更新：查詢 GitHub Releases 的正式版（ADR-024，只有 Android）。
  final updates = UpdateController(
    platform: platformUpdater(),
    settingsDir: Directory('${support.path}/${AppDataDirs.update}'),
    cacheDir: await getApplicationCacheDirectory(),
  );
  await updates.init();
  // TAK Server 或電台連線、或導航中時常駐背景（Android 前景服務），App 進背景或鎖屏後仍持續收發與導航。
  BackgroundKeeper(
    service: platformLinkService(),
    source: Listenable.merge([tak, mesh, nav]),
    links: () => BackgroundLinks(
      tak: tak.active,
      mesh: mesh.connectedOrTrying,
      nav: nav.phase == NavPhase.navigating,
    ),
    strings: locale.strings,
  );
  runApp(
    NexTakApp(
      core: RustCoreBridge(),
      maps: maps,
      locale: locale,
      markers: markers,
      exercise: exercise,
      emergency: emergency,
      tak: tak,
      room: room,
      device: device,
      chatPhotos: DeviceChatPhotos(),
      voiceRecorder: DeviceVoiceRecorder(),
      voicePlayer: DeviceVoicePlayer(),
      lobby: lobby,
      mesh: mesh,
      nav: nav,
      routingData: routingData,
      updates: updates,
      location: const DeviceLocationSource(),
      shareInbox: platformShareInbox(),
      displaySettings: displaySettings,
      tracks: tracks,
      geofences: geofences,
      casualties: casualties,
      shapes: shapes,
      rangeRings: rangeRings,
      routePlans: routePlans,
      aar: aar,
      terrain: terrain,
      workDir: await getTemporaryDirectory(),
      photos: DevicePhotoSource(),
      coords: const RustCoordBridge(),
      wiper: LocalDataWiper(
        supportDir: support,
        cacheDir: await getApplicationCacheDirectory(),
        tempDir: await getTemporaryDirectory(),
        secrets: const SecureSecretStore(),
        platform: platformWipe(),
        beforeWipe: () async {
          await aar.stop();
          await Future.wait([
            tak.disconnect(),
            mesh.disconnect(remember: false),
          ]);
        },
      ),
    ),
  );
}

class NexTakApp extends StatefulWidget {
  const NexTakApp({
    super.key,
    required this.core,
    required this.maps,
    this.locale,
    this.markers,
    this.exercise,
    this.emergency,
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
    this.location,
    this.heading = const DeviceHeadingSource(),
    this.shareInbox,
    this.wiper,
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

  /// 介面語言設定；null 時用不存檔的預設（跟隨系統，測試用）。
  final LocaleController? locale;
  final MarkerController? markers;
  final ExerciseController? exercise;
  final EmergencyController? emergency;
  final TakController? tak;

  /// 房間（掃碼入場）；null 時不顯示。
  final RoomController? room;

  /// 加入場次前的手機狀態檢查與分享。
  final DeviceStatus device;

  /// 聊天的照片與語音；null 時不顯示（測試用）。
  final ChatPhotos? chatPhotos;
  final VoiceRecorder? voiceRecorder;
  final VoicePlayer? voicePlayer;

  /// 大廳與場地管理；null 時不顯示。
  final LobbyController? lobby;
  final MeshController? mesh;
  final NavController? nav;
  final RoutingDataController? routingData;
  final UpdateController? updates;

  /// 主畫面的本機定位；null 時不取得定位（測試用）。
  final LocationSource? location;

  /// 手機朝向（導航箭頭、地圖朝向模式）；測試時替換。
  final HeadingSource heading;
  final ShareInbox? shareInbox;

  /// 清除本機資料（設定頁）；null 時不顯示。
  final DataWiper? wiper;

  /// 過期單位保留時間；null 時用預設值、設定頁不顯示。
  final DisplaySettings? displaySettings;

  /// 座標格式與前往座標；null 時不顯示。
  final CoordBridge? coords;

  /// 移動軌跡；null 時不記錄、不顯示。
  final TrackController? tracks;

  /// 電子圍籬；null 時不顯示。
  final GeofenceController? geofences;

  /// 暫存檔資料夾（打包資料包等）；null 時不顯示需要它的功能（測試用）。
  final Directory? workDir;

  /// 相機與相簿（拍照標記）；null 時不顯示（測試用）。
  final PhotoSource? photos;

  /// 傷患回報；null 時不顯示（測試用）。
  final CasualtyController? casualties;
  final ShapeController? shapes;
  final RangeRingController? rangeRings;
  final RoutePlanController? routePlans;
  final AarRecorder? aar;
  final TerrainService? terrain;

  @override
  State<NexTakApp> createState() => _NexTakAppState();
}

class _NexTakAppState extends State<NexTakApp> {
  late final LocaleController _locale = widget.locale ?? LocaleController();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_locale, ?widget.displaySettings]),
      builder: (context, _) => MaterialApp(
        // 夜間紅光模式（ROADMAP 1.19）。
        builder: (context, child) => NightModeFilter(
          enabled: widget.displaySettings?.nightMode ?? false,
          child: child ?? const SizedBox.shrink(),
        ),
        debugShowCheckedModeBanner: false,
        onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
        // 深色戰術主題（ADR-026），全 App 共用。
        theme: buildNexTakTheme(),
        // material_ui 的 GlobalMaterialLocalizations.delegates 涵蓋 Material、Cupertino、Widgets。
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: supportedAppLocales,
        // 固定語言時用 locale；跟隨系統時 locale 為 null，交給 resolveAppLocale。
        locale: _locale.fixedLocale,
        localeListResolutionCallback: (locales, _) => resolveAppLocale(locales),
        home: HomePage(
          core: widget.core,
          maps: widget.maps,
          locale: _locale,
          markers: widget.markers,
          exercise: widget.exercise,
          emergency: widget.emergency,
          tak: widget.tak,
          room: widget.room,
          lobby: widget.lobby,
          device: widget.device,
          chatPhotos: widget.chatPhotos,
          voiceRecorder: widget.voiceRecorder,
          voicePlayer: widget.voicePlayer,
          mesh: widget.mesh,
          nav: widget.nav,
          routingData: widget.routingData,
          updates: widget.updates,
          location: widget.location,
          heading: widget.heading,
          shareInbox: widget.shareInbox,
          wiper: widget.wiper,
          displaySettings: widget.displaySettings,
          coords: widget.coords,
          tracks: widget.tracks,
          geofences: widget.geofences,
          workDir: widget.workDir,
          photos: widget.photos,
          casualties: widget.casualties,
          shapes: widget.shapes,
          rangeRings: widget.rangeRings,
          routePlans: widget.routePlans,
          aar: widget.aar,
          terrain: widget.terrain,
        ),
      ),
    );
  }
}
