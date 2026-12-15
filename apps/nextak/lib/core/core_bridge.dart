import '../src/rust/api/core.dart' as rust;

export '../src/rust/api/core.dart' show PositionDto;

/// UI 與 Rust 核心之間的介面。測試時可替換為假實作，不需載入原生函式庫。
abstract class CoreBridge {
  String coreVersion();
  String encodePositionCot(rust.PositionDto position);
  rust.PositionDto decodePositionCot(String xml);
}

/// 透過 flutter_rust_bridge 呼叫 core/nextak-ffi。
class RustCoreBridge implements CoreBridge {
  @override
  String coreVersion() => rust.coreVersion();

  @override
  String encodePositionCot(rust.PositionDto position) =>
      rust.encodePositionCot(position: position);

  @override
  rust.PositionDto decodePositionCot(String xml) =>
      rust.decodePositionCot(xml: xml);
}
