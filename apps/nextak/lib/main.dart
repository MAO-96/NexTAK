import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'background/link_service.dart';
import 'core/core_bridge.dart';
import 'home_page.dart';
import 'l10n/app_localizations.dart';
import 'l10n/locale.dart';
import 'map/map_services.dart';
import 'mesh/mesh_bridge.dart';
import 'mesh/mesh_controller.dart';
import 'mesh/mesh_link.dart';
import 'mesh/mesh_settings.dart';
import 'src/rust/frb_generated.dart';
import 'tak/location_source.dart';
import 'tak/tak_bridge.dart';
import 'tak/tak_controller.dart';
import 'tak/tak_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final maps = await MapServices.create();
  final support = await getApplicationSupportDirectory();
  final tak = TakController(
    bridge: const RustTakBridge(),
    settingsStore: TakSettingsStore(
      rootDir: Directory('${support.path}/tak'),
      secrets: const SecureSecretStore(),
    ),
    location: const DeviceLocationSource(),
  );
  await tak.init();
  // Meshtastic 與 TAK Server 共用 uid 與呼號，ATAK 端看到的是同一個人。
  final mesh = MeshController(
    bridge: const RustMeshBridge(),
    link: BleMeshLink(),
    location: const DeviceLocationSource(),
    settingsStore: MeshSettingsStore(
      rootDir: Directory('${support.path}/mesh'),
    ),
    identity: () async {
      final uid = await tak.settingsStore.uid();
      final callsign = tak.settings?.callsign ?? '';
      return MeshIdentity(
        uid: uid,
        callsign: callsign.isEmpty ? uid : callsign,
      );
    },
  );
  await mesh.init();
  // TAK Server 或電台連線時常駐背景（Android 前景服務），App 進背景或鎖屏後仍持續收發。
  BackgroundKeeper(
    service: platformLinkService(),
    source: Listenable.merge([tak, mesh]),
    links: () => BackgroundLinks(tak: tak.active, mesh: mesh.connectedOrTrying),
  );
  runApp(NexTakApp(core: RustCoreBridge(), maps: maps, tak: tak, mesh: mesh));
}

class NexTakApp extends StatelessWidget {
  const NexTakApp({
    super.key,
    required this.core,
    required this.maps,
    this.tak,
    this.mesh,
  });

  final CoreBridge core;
  final MapServices maps;
  final TakController? tak;
  final MeshController? mesh;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32),
          brightness: Brightness.dark,
        ),
      ),
      // material_ui 的 GlobalMaterialLocalizations.delegates 涵蓋 Material、Cupertino、Widgets。
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: supportedAppLocales,
      localeListResolutionCallback: (locales, _) => resolveAppLocale(locales),
      home: HomePage(core: core, maps: maps, tak: tak, mesh: mesh),
    );
  }
}
