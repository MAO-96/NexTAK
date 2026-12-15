import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'core/core_bridge.dart';
import 'home_page.dart';
import 'l10n/app_localizations.dart';
import 'l10n/locale.dart';
import 'map/map_services.dart';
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
  runApp(NexTakApp(core: RustCoreBridge(), maps: maps, tak: tak));
}

class NexTakApp extends StatelessWidget {
  const NexTakApp({
    super.key,
    required this.core,
    required this.maps,
    this.tak,
  });

  final CoreBridge core;
  final MapServices maps;
  final TakController? tak;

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
      home: HomePage(core: core, maps: maps, tak: tak),
    );
  }
}
