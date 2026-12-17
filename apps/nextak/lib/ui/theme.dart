import 'package:material_ui/material_ui.dart';

/// NexTAK 的深色戰術主題（ADR-026）：低亮度底色、高對比文字、大觸控區，
/// 夜間與戴手套時也好按。所有頁面共用這一份，不在各頁自訂顏色。
abstract final class NexTakColors {
  /// 地圖上浮動控制項的底色（半透明深色，不擋地圖）。
  static const hud = Color(0xE6121614);
  static const hudBorder = Color(0x33FFFFFF);

  /// 主色：橄欖綠。
  static const accent = Color(0xFF9CCC65);

  /// 狀態色：連線中、注意、離線。
  static const ok = Color(0xFF66BB6A);
  static const warn = Color(0xFFFFB300);
  static const idle = Color(0xFF8A938E);
  static const danger = Color(0xFFEF5350);
}

/// 觸控區最小尺寸（邏輯像素）。主要操作一律不小於此值。
const double kNexTakTouch = 56;

ThemeData buildNexTakTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF556B2F),
        brightness: Brightness.dark,
      ).copyWith(
        primary: NexTakColors.accent,
        onPrimary: const Color(0xFF10200A),
        surface: const Color(0xFF121614),
        surfaceContainerLowest: const Color(0xFF0B0E0C),
        surfaceContainerLow: const Color(0xFF161B18),
        surfaceContainer: const Color(0xFF1A201C),
        surfaceContainerHigh: const Color(0xFF212823),
        surfaceContainerHighest: const Color(0xFF29312B),
        error: NexTakColors.danger,
      );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 60,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      minVerticalPadding: 12,
      minTileHeight: kNexTakTouch,
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, kNexTakTouch),
        textStyle: base.textTheme.titleMedium,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, kNexTakTouch),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(kNexTakTouch - 8, kNexTakTouch - 8),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.surfaceContainerHighest,
      contentTextStyle: base.textTheme.bodyLarge?.copyWith(
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
  );
}
