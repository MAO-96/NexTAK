import 'dart:typed_data';

/// 移除照片的拍攝位置、時間與機型等資訊，只保留顯示方向。
///
/// 支援 JPEG 與 PNG（系統選圖器縮圖後的格式）；其他格式無法確定已移除，回傳 null。
Uint8List? stripPhotoMetadata(Uint8List b) {
  if (b.length > 4 && b[0] == 0xFF && b[1] == 0xD8) return _jpeg(b);
  const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (b.length > 8 && [for (var i = 0; i < 8; i++) b[i]].join() == png.join()) {
    return _png(b);
  }
  return null;
}

Uint8List? _jpeg(Uint8List b) {
  final body = BytesBuilder(copy: false);
  var orientation = 1;
  var i = 2;
  while (true) {
    if (i + 4 > b.length || b[i] != 0xFF) return null;
    final marker = b[i + 1];
    final end = i + 2 + (b[i + 2] << 8 | b[i + 3]);
    if (end > b.length) return null;
    // APP1（EXIF、XMP）、APP3 以後與註解都可能帶位置；APP0、APP2（色彩）、APP14 影響顯示。
    final app = marker >= 0xE0 && marker <= 0xEF;
    final keep =
        marker != 0xFE &&
        (!app || marker == 0xE0 || marker == 0xE2 || marker == 0xEE);
    // APP2 也可能放 MPF（附帶第二張原圖），只留 ICC 色彩描述。
    final icc =
        marker != 0xE2 ||
        (end - i > 15 &&
            String.fromCharCodes(b, i + 4, i + 15) == 'ICC_PROFILE');
    if (marker == 0xE1 && orientation == 1) {
      orientation = _orientation(Uint8List.sublistView(b, i + 4, end));
    }
    if (keep && icc) body.add(Uint8List.sublistView(b, i, end));
    i = end;
    if (marker == 0xDA) break;
  }
  // 圖片結尾之後可能還接著其他資料（例如動態照片的影片），一併去除。
  final stop = _endOfImage(b, i);
  if (stop == null) return null;
  body.add(Uint8List.sublistView(b, i, stop));
  final out = BytesBuilder(copy: false)..add([0xFF, 0xD8]);
  if (orientation != 1) {
    out.add([
      0xFF, 0xE1, 0, 34, //
      0x45, 0x78, 0x69, 0x66, 0, 0, // "Exif"
      0x4D, 0x4D, 0, 42, 0, 0, 0, 8, // 大端序 TIFF，IFD0 在 8
      0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0, //
      0, 0, 0, 0,
    ]);
  }
  out.add(body.takeBytes());
  return out.takeBytes();
}

/// 影像結束標記（EOI）之後的位置；`from` 為第一段掃描資料。
int? _endOfImage(Uint8List b, int from) {
  for (var i = from; i + 1 < b.length; i++) {
    if (b[i] == 0xFF && b[i + 1] == 0xD9) return i + 2;
  }
  return null;
}

/// EXIF 的顯示方向（1–8）；讀不到時為 1。
int _orientation(Uint8List app1) {
  if (app1.length < 14 || String.fromCharCodes(app1, 0, 4) != 'Exif') return 1;
  final t = ByteData.sublistView(app1, 6);
  final e = t.getUint8(0) == 0x49 ? Endian.little : Endian.big;
  final ifd = t.getUint32(4, e);
  if (ifd + 2 > t.lengthInBytes) return 1;
  final n = t.getUint16(ifd, e);
  for (var k = 0; k < n; k++) {
    final at = ifd + 2 + k * 12;
    if (at + 12 > t.lengthInBytes) return 1;
    if (t.getUint16(at, e) == 0x0112) {
      final v = t.getUint16(at + 8, e);
      return v >= 1 && v <= 8 ? v : 1;
    }
  }
  return 1;
}

Uint8List? _png(Uint8List b) {
  const keep = {
    'IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'gAMA', 'cHRM', 'sRGB', 'iCCP', //
  };
  final d = ByteData.sublistView(b);
  final out = BytesBuilder(copy: false)..add(Uint8List.sublistView(b, 0, 8));
  var i = 8;
  while (i + 12 <= b.length) {
    final end = i + 12 + d.getUint32(i);
    if (end > b.length) return null;
    final type = String.fromCharCodes(b, i + 4, i + 8);
    if (keep.contains(type)) out.add(Uint8List.sublistView(b, i, end));
    if (type == 'IEND') return out.takeBytes();
    i = end;
  }
  return null;
}
