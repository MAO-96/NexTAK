import 'package:material_ui/material_ui.dart';

/// NexTAK 的深色戰術主題（ADR-026，視覺基準 ROADMAP 0.16）：低調、有質感。
///
/// - 底色是帶一點綠的石墨黑，不是純黑；面板以細線分層，不靠陰影與大色塊。
/// - 主色是低彩度的鼠尾草綠，只用在「目前選取」與主要動作，不整頁塗滿。
/// - 狀態色（正常、注意、離線、危險）降低彩度，夜間不刺眼，但彼此仍好分辨。
/// - 數字一律等寬（距離、座標、時間跳動時不晃）。
/// - 大觸控區（至少 [kNexTakTouch]），戴手套也好按。
///
/// 所有頁面共用這一份，不在各頁自訂顏色。
abstract final class NexTakColors {
  /// 地圖上浮動控制項的底色（半透明石墨，不擋地圖）。
  static const hud = Color(0xEB0D100E);

  /// 浮動控制項與卡片的細框線。
  static const hudBorder = Color(0x26E4E8DF);

  /// 分隔線（比框線更淡）。
  static const hairline = Color(0x1AE4E8DF);

  /// 主色：低彩度鼠尾草綠。
  static const accent = Color(0xFFB3C294);

  /// 主色上的文字。
  static const onAccent = Color(0xFF151C0E);

  /// 主要文字（米白，不用純白）與次要文字。
  static const text = Color(0xFFE3E6DF);
  static const textDim = Color(0xFF959D95);

  /// 狀態色：連線中、注意、離線、危險。
  static const ok = Color(0xFF86B57A);
  static const warn = Color(0xFFD9A846);
  static const idle = Color(0xFF7D867F);
  static const danger = Color(0xFFE05A4E);

  /// 底色層級（由深到淺）。
  static const base = Color(0xFF0B0D0C);
  static const surface = Color(0xFF111412);
  static const surfaceLow = Color(0xFF151916);
  static const surfaceMid = Color(0xFF1A1E1B);
  static const surfaceHigh = Color(0xFF202521);
  static const surfaceTop = Color(0xFF282E29);
}

/// 觸控區最小尺寸（邏輯像素）。主要操作一律不小於此值。
const double kNexTakTouch = 56;

/// 圓角：小（按鈕、晶片）、中（卡片、地圖按鈕）、大（面板、對話框）。
abstract final class NexTakRadius {
  static const double s = 8;
  static const double m = 12;
  static const double l = 18;
}

/// 數字等寬，讀數跳動時不晃。
const List<FontFeature> kTabular = [FontFeature.tabularFigures()];

TextTheme _textTheme(TextTheme t) {
  TextStyle? s(TextStyle? x, {double? spacing, FontWeight? weight}) =>
      x?.copyWith(
        fontFeatures: kTabular,
        letterSpacing: spacing,
        fontWeight: weight,
      );
  return t
      .copyWith(
        titleLarge: s(t.titleLarge, spacing: 0.2, weight: FontWeight.w600),
        titleMedium: s(t.titleMedium, spacing: 0.15, weight: FontWeight.w600),
        titleSmall: s(t.titleSmall, spacing: 0.3, weight: FontWeight.w600),
        bodyLarge: s(t.bodyLarge),
        bodyMedium: s(t.bodyMedium),
        bodySmall: s(t.bodySmall),
        labelLarge: s(t.labelLarge, spacing: 0.4, weight: FontWeight.w600),
        labelMedium: s(t.labelMedium, spacing: 0.6, weight: FontWeight.w600),
        labelSmall: s(t.labelSmall, spacing: 0.8, weight: FontWeight.w600),
      )
      .apply(bodyColor: NexTakColors.text, displayColor: NexTakColors.text);
}

ThemeData buildNexTakTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF5B6B45),
        brightness: Brightness.dark,
      ).copyWith(
        primary: NexTakColors.accent,
        onPrimary: NexTakColors.onAccent,
        primaryContainer: const Color(0xFF2E3826),
        onPrimaryContainer: const Color(0xFFD6E2BE),
        secondary: const Color(0xFFB8B39C),
        onSecondary: const Color(0xFF1E1C12),
        secondaryContainer: const Color(0xFF34332A),
        onSecondaryContainer: const Color(0xFFE2DDC6),
        surface: NexTakColors.surface,
        onSurface: NexTakColors.text,
        onSurfaceVariant: NexTakColors.textDim,
        surfaceContainerLowest: NexTakColors.base,
        surfaceContainerLow: NexTakColors.surfaceLow,
        surfaceContainer: NexTakColors.surfaceMid,
        surfaceContainerHigh: NexTakColors.surfaceHigh,
        surfaceContainerHighest: NexTakColors.surfaceTop,
        outline: const Color(0xFF59615A),
        outlineVariant: const Color(0xFF2C322D),
        error: NexTakColors.danger,
      );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  final text = _textTheme(base.textTheme);
  const hairline = BorderSide(color: NexTakColors.hudBorder);
  RoundedRectangleBorder rounded(double r, {bool border = false}) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(r),
        side: border ? hairline : BorderSide.none,
      );
  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 60,
      titleSpacing: 4,
      titleTextStyle: text.titleLarge,
      shape: const Border(bottom: BorderSide(color: NexTakColors.hairline)),
    ),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      minTileHeight: kNexTakTouch,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      iconColor: scheme.onSurfaceVariant,
      titleTextStyle: text.bodyLarge,
      subtitleTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, kNexTakTouch),
        textStyle: text.titleMedium,
        shape: rounded(NexTakRadius.m),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, kNexTakTouch),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outline),
        shape: rounded(NexTakRadius.m),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: rounded(NexTakRadius.s),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(kNexTakTouch - 8, kNexTakTouch - 8),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(48, 48),
        side: BorderSide(color: scheme.outline),
        selectedBackgroundColor: scheme.primaryContainer,
        selectedForegroundColor: scheme.onPrimaryContainer,
        shape: rounded(NexTakRadius.s),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainer,
      selectedColor: scheme.primaryContainer,
      side: hairline,
      shape: rounded(NexTakRadius.s),
      labelStyle: text.labelLarge,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NexTakRadius.m),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NexTakRadius.m),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NexTakRadius.m),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),
    switchTheme: SwitchThemeData(
      // 停用時交回 Material 預設（變淡），一眼看得出不能切換。
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled)
            ? null
            : s.contains(WidgetState.selected)
            ? scheme.onPrimary
            : scheme.onSurfaceVariant,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled)
            ? null
            : s.contains(WidgetState.selected)
            ? scheme.primary
            : scheme.surfaceContainerHighest,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.disabled) ? null : scheme.outline,
      ),
    ),
    sliderTheme: SliderThemeData(
      inactiveTrackColor: scheme.surfaceContainerHighest,
      thumbColor: scheme.primary,
      activeTrackColor: scheme.primary,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      dragHandleSize: const Size(36, 4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(NexTakRadius.l),
        ),
        side: hairline,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      shape: rounded(NexTakRadius.l, border: true),
      titleTextStyle: text.titleLarge,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerHigh,
      shape: rounded(NexTakRadius.m, border: true),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: NexTakColors.surfaceTop,
        borderRadius: BorderRadius.circular(NexTakRadius.s),
        border: Border.all(color: NexTakColors.hudBorder),
      ),
      textStyle: text.labelMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.surfaceContainerHighest,
      shape: rounded(NexTakRadius.m, border: true),
      contentTextStyle: text.bodyLarge,
      actionTextColor: scheme.primary,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      shape: rounded(NexTakRadius.m, border: true),
    ),
    dividerTheme: const DividerThemeData(
      color: NexTakColors.hairline,
      space: 1,
    ),
    badgeTheme: const BadgeThemeData(
      backgroundColor: NexTakColors.danger,
      textColor: Colors.white,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHighest,
    ),
  );
}
