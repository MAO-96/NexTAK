@Tags(['rust'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/map/map_data_bridge.dart';
import 'package:nextak/src/rust/api/core.dart';
import 'package:nextak/src/rust/frb_generated.dart';

/// 以真正的 Rust 核心（主機版）驗證 Dart ↔ Rust 綁定。
/// 先在 core/ 執行 `cargo build --release -p nextak_ffi`，否則本測試略過。
String? _nativeLib() {
  const dir = '../../core/target/release';
  for (final name in [
    'libnextak_ffi.so',
    'libnextak_ffi.dylib',
    'nextak_ffi.dll',
  ]) {
    if (File('$dir/$name').existsSync()) return '$dir/$name';
  }
  return null;
}

void main() {
  final lib = _nativeLib();

  setUpAll(() async {
    if (lib != null) await RustLib.init();
  });

  test('Dart → Rust → Dart CoT 往返', () {
    expect(coreVersion(), startsWith('nextak-core '));
    const p = PositionDto(
      uid: 'DART-TEST',
      callsign: 'DELTA & 1',
      lat: 22.6,
      lon: 120.3,
      haeM: 15.5,
      timestampMs: 1767225600000,
      staleMs: 1767225660000,
    );
    final xml = encodePositionCot(position: p);
    expect(xml, contains('uid="DART-TEST"'));
    expect(xml, contains('callsign="DELTA &amp; 1"'));
    expect(decodePositionCot(xml: xml), p);
    expect(() => decodePositionCot(xml: '<bad'), throwsA(anything));
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);

  test('Dart → Rust 圖資：ATAK 地圖來源與 MBTiles 寫讀', () async {
    const bridge = RustMapDataBridge();
    final src = bridge.parseAtakMapSource(
      '<customMapSource><name>T</name><maxZoom>5</maxZoom>'
      '<url>https://x.example/{\$z}/{\$x}/{\$y}.png</url></customMapSource>',
    );
    expect(src.tileUrls, ['https://x.example/{z}/{x}/{y}.png']);
    expect(
      () => bridge.parseAtakMapSource('<kml/>'),
      throwsA(
        predicate((e) => mapDataErrorCode(e!) == 'MAPDATA_NOT_MAP_SOURCE'),
      ),
    );

    final dir = await Directory.systemTemp.createTemp('nextak-mbtiles');
    final path = '${dir.path}/t.mbtiles';
    await bridge.mbtilesCreate(
      path,
      const TilePackageInfoDto(
        name: 'T',
        format: TileFormat.png,
        minZoom: 0,
        maxZoom: 1,
      ),
    );
    const id = TileIdDto(z: 1, x: 1, y: 0);
    expect(await bridge.mbtilesMissingTiles(path, [id]), [id]);
    await bridge.mbtilesPutTiles(path, [
      TileDataDto(id: id, data: Uint8List.fromList([1, 2, 3])),
    ]);
    expect(await bridge.mbtilesMissingTiles(path, [id]), isEmpty);
    final info = await bridge.readMbtilesInfo(path);
    expect(info.format, TileFormat.png);
    expect(info.name, 'T');
    await dir.delete(recursive: true);
  }, skip: lib == null ? '尚未建置主機版 Rust 核心' : false);
}
