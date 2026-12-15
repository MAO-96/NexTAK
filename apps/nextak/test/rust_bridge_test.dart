@Tags(['rust'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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
}
