/// 地圖單位的新舊程度（ROADMAP 1.8）：依最後收到時間與 CoT stale 時間淡化。
enum UnitFreshness {
  /// 最近有更新。
  fresh,

  /// 超過 [defaultAgingAfter]（或單位自己的門檻）沒收到更新，但還沒過期。
  aging,

  /// 已超過對方宣告的 stale 時間，保留到 [DisplaySettings.keepStale] 後移除。
  stale,
}

/// 超過這段時間沒收到更新就開始淡化（Mesh 回報間隔較長時由呼叫端放寬）。
const defaultAgingAfter = Duration(minutes: 2);

/// 把對方宣告的過期時間換成本機時鐘：本機收到時間 + 對方的（stale − time）。
/// 對方時鐘快慢不影響；時間欄位不合理時沿用原值。
int localStaleMs({
  required int receivedMs,
  required int timestampMs,
  required int staleMs,
}) {
  final window = staleMs - timestampMs;
  if (timestampMs <= 0 || window < 0 || window > _maxStaleWindowMs) {
    return staleMs;
  }
  return receivedMs + window;
}

const _maxStaleWindowMs = 7 * 24 * 3600 * 1000;

UnitFreshness unitFreshness({
  required int nowMs,
  required int receivedMs,
  required int staleMs,
  Duration agingAfter = defaultAgingAfter,
}) {
  if (nowMs > staleMs) return UnitFreshness.stale;
  if (nowMs - receivedMs > agingAfter.inMilliseconds) {
    return UnitFreshness.aging;
  }
  return UnitFreshness.fresh;
}

/// 地圖圓點不透明度。
double unitOpacity(UnitFreshness f) => switch (f) {
  UnitFreshness.fresh => 1,
  UnitFreshness.aging => 0.7,
  UnitFreshness.stale => 0.35,
};

/// 距離最後更新幾分鐘（無條件捨去）；未滿 1 分鐘回傳 0。
int minutesSince({required int nowMs, required int receivedMs}) =>
    nowMs <= receivedMs ? 0 : (nowMs - receivedMs) ~/ 60000;
