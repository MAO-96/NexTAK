import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// 夜間紅光模式（ROADMAP 1.19）：把畫面轉成只有紅色，再整體調暗。
///
/// 紅色權重較高（0.55R + 0.35G + 0.10B），讓警報等紅色元素在紅光下仍比一般文字醒目；
/// 綠、藍輸出為 0，保留透明度。隊伍色等色相差異在夜間模式下只剩亮度差。
const List<double> kNightRedMatrix = [
  0.55 * 0.9, 0.35 * 0.9, 0.10 * 0.9, 0, 0, //
  0, 0, 0, 0, 0, //
  0, 0, 0, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// 夜間模式時對 App 畫面套用紅色濾鏡。地圖引擎是原生畫面，不一定吃得到濾鏡，
/// 地圖上另外由 [NightMapOverlay] 蓋一層暗紅。系統鍵盤、狀態列與系統對話框不受影響。
class NightModeFilter extends StatelessWidget {
  const NightModeFilter({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.black,
        systemNavigationBarColor: Colors.black,
      ),
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(kNightRedMatrix),
        child: child,
      ),
    );
  }
}

/// 蓋在地圖上的暗紅層（夜間模式）：原生地圖畫面吃不到 Flutter 濾鏡時，至少變暗變紅。
/// 不攔截觸控。
class NightMapOverlay extends StatelessWidget {
  const NightMapOverlay({super.key});

  static const color = Color(0x99200000);

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: ColoredBox(key: Key('night-mode-overlay'), color: color),
  );
}
