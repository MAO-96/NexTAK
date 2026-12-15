import 'package:material_ui/material_ui.dart';

import 'core/core_bridge.dart';
import 'home_page.dart';
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  runApp(NexTakApp(core: RustCoreBridge()));
}

class NexTakApp extends StatelessWidget {
  const NexTakApp({super.key, required this.core});

  final CoreBridge core;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NexTAK',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E7D32),
          brightness: Brightness.dark,
        ),
      ),
      home: HomePage(core: core),
    );
  }
}
