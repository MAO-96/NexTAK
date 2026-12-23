import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/chat/photo_privacy.dart';

List<int> _segment(int marker, List<int> body) => [
  0xFF, marker, (body.length + 2) >> 8, (body.length + 2) & 0xFF, ...body, //
];

/// 小端序 EXIF：方向 6，以及代表 GPS 的內容。
final _exif = _segment(0xE1, [
  ...'Exif'.codeUnits, 0, 0, 0x49, 0x49, 42, 0, 8, 0, 0, 0, //
  1, 0, 0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0,
  ...'GPS-SECRET'.codeUnits,
]);

void main() {
  test('JPEG：去除位置、註解與結尾後的資料，保留方向與影像', () {
    final scan = [
      ..._segment(0xDA, [1, 2, 3]),
      9, 0xFF, 0, 8, 0xFF, 0xD9, //
    ];
    final out = stripPhotoMetadata(
      Uint8List.fromList([
        0xFF, 0xD8, //
        ..._segment(0xE0, 'JFIF'.codeUnits),
        ..._exif,
        ..._segment(0xE1, 'http://ns.adobe.com GPS-SECRET'.codeUnits),
        ..._segment(0xE2, 'MPF GPS-SECRET'.codeUnits),
        ..._segment(0xFE, 'GPS-SECRET'.codeUnits),
        ..._segment(0xDB, [7, 7]),
        ...scan,
        ...'MOTION-GPS-SECRET'.codeUnits,
      ]),
    )!;
    final text = String.fromCharCodes(out);
    expect(text, isNot(contains('SECRET')));
    expect(text, contains('JFIF'));
    expect(out.sublist(out.length - scan.length), scan);
    // 再處理一次結果不變，代表方向仍讀得到。
    expect(out.sublist(0, 4), [0xFF, 0xD8, 0xFF, 0xE1]);
    expect(stripPhotoMetadata(out), out);
  });

  test('PNG：只保留顯示需要的區塊', () {
    List<int> chunk(String type, List<int> body) => [
      0, 0, 0, body.length, ...type.codeUnits, ...body, 0, 0, 0, 0, //
    ];
    const head = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    final out = stripPhotoMetadata(
      Uint8List.fromList([
        ...head,
        ...chunk('IHDR', [1]),
        ...chunk('eXIf', 'SECRET'.codeUnits),
        ...chunk('tEXt', 'SECRET'.codeUnits),
        ...chunk('IDAT', [2]),
        ...chunk('IEND', []),
      ]),
    );
    expect(out, [
      ...head,
      ...chunk('IHDR', [1]),
      ...chunk('IDAT', [2]),
      ...chunk('IEND', []),
    ]);
  });

  test('不認得或不完整的檔案不送出', () {
    for (final bad in [
      <int>[],
      'RIFFxxxxWEBP'.codeUnits,
      [0xFF, 0xD8, 0xFF, 0xE1, 0xFF, 0xFF],
      [
        0xFF,
        0xD8,
        ..._segment(0xDA, [1]),
        5,
        5,
      ],
    ]) {
      expect(stripPhotoMetadata(Uint8List.fromList(bad)), isNull);
    }
  });
}
