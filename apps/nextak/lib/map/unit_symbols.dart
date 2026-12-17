import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// 標記的敵我框形（ROADMAP 1.16）：依 MIL-STD-2525 慣例，
/// 友軍藍色長方形、敵軍紅色菱形、中立綠色正方形、不明黃色四葉形。
enum UnitFrame { friendly, hostile, neutral, unknown }

/// CoT 類型 → 框形；不是原子類型（`a-…`，例如點標記 `b-m-p-…`）時為 null，
/// 地圖上仍畫成圓點。假定友軍（a）算友軍；可疑、假冒（s、j、k）算敵軍。
UnitFrame? unitFrameForCot(String cotType) {
  final p = cotType.split('-');
  if (p.length < 2 || p[0] != 'a') return null;
  return switch (p[1]) {
    'f' || 'a' => UnitFrame.friendly,
    'h' || 's' || 'j' || 'k' => UnitFrame.hostile,
    'n' => UnitFrame.neutral,
    _ => UnitFrame.unknown,
  };
}

/// 框形填色與外框色（2525 的淺色填色，外框黑色）。
Color unitFrameFill(UnitFrame f) => switch (f) {
  UnitFrame.friendly => const Color(0xFF80E0FF),
  UnitFrame.hostile => const Color(0xFFFF8080),
  UnitFrame.neutral => const Color(0xFFAAFFAA),
  UnitFrame.unknown => const Color(0xFFFFFF80),
};

/// 地圖圖示上的名稱最多顯示幾個字（超過以 … 結尾）。
const int kUnitLabelMaxChars = 16;

String unitLabelText(String label) {
  final runes = label.trim().runes.toList();
  if (runes.length <= kUnitLabelMaxChars) return label.trim();
  return '${String.fromCharCodes(runes.take(kUnitLabelMaxChars - 1))}…';
}

/// 框形在圖示中的邏輯大小（寬、高）；長方形 1.5:1，其餘為正方形外接框。
const double _frameH = 22;
const double _frameW = 33;
const double _labelGap = 2;
const double _labelSize = 12;
const double _diamondHalf = _frameH / 2 * 1.35;

/// 產生地圖圖示（PNG）：框形在正中央，名稱在框形下方；上方留同樣高度的空白，
/// 讓圖示以中心對齊座標時框形剛好在標記位置上。名稱用系統字型畫進圖裡，
/// 不依賴底圖樣式的字型檔（匯入的點陣底圖沒有字型來源）。
Future<UnitSymbolImage> renderUnitSymbol(
  UnitFrame frame,
  String label, {
  double pixelRatio = 3,
}) async {
  final text = unitLabelText(label);
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        fontSize: _labelSize,
        color: Colors.white,
        fontWeight: FontWeight.w600,
        shadows: [
          Shadow(blurRadius: 2, color: Colors.black),
          Shadow(blurRadius: 4, color: Colors.black),
        ],
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final labelH = text.isEmpty ? 0.0 : painter.height + _labelGap;
  // 框形上下半高（菱形較高），外框線再留 2 px。
  final half = (frame == UnitFrame.hostile ? _diamondHalf : _frameH / 2) + 2;
  final w = math.max(_frameW + 4, painter.width + 4).ceilToDouble();
  final h = (2 * (half + labelH)).ceilToDouble();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixelRatio);
  final center = Offset(w / 2, h / 2);
  final path = unitFramePath(frame, center);
  canvas
    ..drawPath(path, Paint()..color = unitFrameFill(frame))
    ..drawPath(
      path,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  if (text.isNotEmpty) {
    painter.paint(
      canvas,
      Offset((w - painter.width) / 2, center.dy + half + _labelGap),
    );
  }
  painter.dispose();
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (w * pixelRatio).ceil(),
    (h * pixelRatio).ceil(),
  );
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final result = UnitSymbolImage(
    data!.buffer.asUint8List(),
    image.width,
    image.height,
    pixelRatio,
  );
  image.dispose();
  return result;
}

/// 框形外框路徑（邏輯座標，以 [c] 為中心）。
Path unitFramePath(UnitFrame frame, Offset c) {
  const r = _frameH / 2;
  switch (frame) {
    case UnitFrame.friendly:
      return Path()
        ..addRect(Rect.fromCenter(center: c, width: _frameW, height: _frameH));
    case UnitFrame.hostile:
      // 菱形外接框比方框大一些，視覺面積才接近。
      const d = _diamondHalf;
      return Path()
        ..moveTo(c.dx, c.dy - d)
        ..lineTo(c.dx + d, c.dy)
        ..lineTo(c.dx, c.dy + d)
        ..lineTo(c.dx - d, c.dy)
        ..close();
    case UnitFrame.neutral:
      return Path()
        ..addRect(Rect.fromCenter(center: c, width: _frameH, height: _frameH));
    case UnitFrame.unknown:
      // 四葉形：四個圓瓣加中心方塊。
      const lobe = r * 0.6;
      const off = r - lobe;
      return Path.combine(
        PathOperation.union,
        Path.combine(
          PathOperation.union,
          Path()
            ..addOval(
              Rect.fromCircle(center: c.translate(0, -off), radius: lobe),
            )
            ..addOval(
              Rect.fromCircle(center: c.translate(0, off), radius: lobe),
            ),
          Path()
            ..addOval(
              Rect.fromCircle(center: c.translate(-off, 0), radius: lobe),
            )
            ..addOval(
              Rect.fromCircle(center: c.translate(off, 0), radius: lobe),
            ),
        ),
        Path()..addRect(
          Rect.fromCenter(center: c, width: off * 2, height: off * 2),
        ),
      );
  }
}

/// 產生好的圖示：PNG 位元組與像素大小。
class UnitSymbolImage {
  const UnitSymbolImage(this.png, this.width, this.height, this.pixelRatio);

  final Uint8List png;
  final int width;
  final int height;
  final double pixelRatio;
}
