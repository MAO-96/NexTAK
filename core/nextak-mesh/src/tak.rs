//! TAK 封包（V1 埠 72、V2 埠 78）與 NexTAK 模型的轉換。
//!
//! V1 只有位置（PLI）與 GeoChat；V2 另有標記、圖形等，本版把有座標的 V2 物件顯示為地圖單位，
//! 聊天回條與分段封包略過。

use nextak_model::emergency::{EmergencyAlert, EmergencyKind, EMERGENCY_CANCEL_TYPE};
use nextak_model::exercise::{ExerciseEvent, EXERCISE_COT_TYPE};
use nextak_model::{
    parse_route_progress_remarks, route_progress_remarks, ChatMessage, ChatTarget, MapMarker,
    PositionReport, SharedRoute, TeamColor, TeamGroup, TeamRole, TravelMode,
};

use crate::error::MeshError;
use crate::proto::{
    emergency_alert, geo_chat::ReceiptType, route, tak_packet, tak_packet_v2, Contact, CotGeoPoint,
    CotHow, CotType, GeoChat, GeoPointSource, Group, Marker, Pli, Route, Status, TakPacket,
    TakPacketV2,
};
use crate::v2;

/// ATAK 的公開聊天室名稱。
pub const ALL_CHAT_ROOMS: &str = "All Chat Rooms";
/// 自己位置的 CoT 類型（友軍地面單位）。
pub const SELF_COT_TYPE: &str = "a-f-G-U-C";
/// 對方沒有給有效期限時使用的值（毫秒）。
pub const DEFAULT_STALE_MS: i64 = 10 * 60 * 1000;
/// 位置有效期限下限：Mesh 更新慢，太短會讓圖示閃爍（毫秒）。
pub const MIN_STALE_MS: i64 = 2 * 60 * 1000;
/// GeoChat 與文字內容上限（位元組，ADR-012）。
pub const MAX_CHAT_BYTES: usize = 200;

/// 從 TAK 封包解出的內容。
#[derive(Debug, Clone, PartialEq)]
pub enum TakItem {
    /// 單位或標記的位置。
    Unit {
        report: PositionReport,
        is_contact: bool,
        cot_type: String,
        /// 使用者的隊伍色與職務；標記或不認得的隊伍為 None。
        group: Option<TeamGroup>,
        /// 標記的備註；沒有或空白為 None。
        remarks: Option<String>,
    },
    Chat(ChatMessage),
    /// 隊友分享的路線（V2）。
    Route(SharedRoute),
    /// 刪除單位或路線（uid）。
    Removed(String),
    /// 演練事件（倒地與救援，ADR-025）；簽章由上層檢查。
    Exercise(ExerciseEvent),
    /// 緊急警報或取消（ADR-027）。
    Emergency(EmergencyAlert),
}

/// V2 路線最多的點數（起點在封包本身，其餘最多 16 個 link）。
pub const MAX_ROUTE_POINTS: usize = 17;
/// 路線名稱上限（位元組），控制封包大小。
const MAX_ROUTE_NAME_BYTES: usize = 24;

/// 自己送出時附帶的身分與狀態。
#[derive(Debug, Clone, PartialEq)]
pub struct SelfInfo {
    pub uid: String,
    pub callsign: String,
    /// 0–100；未知為 None。
    pub battery: Option<u32>,
    pub app_version: String,
    /// 自己的隊伍色與職務（TAK 模組欄位）。
    pub group: TeamGroup,
}

/// TAK 模組的隊伍與職務編號 → 隊伍；隊伍未指定（0）或不認得時為 None。
fn mesh_group(team: i32, role: i32) -> Option<TeamGroup> {
    Some(TeamGroup {
        team: TeamColor::from_mesh_code(team)?,
        role: TeamRole::from_mesh_code(role).unwrap_or_default(),
    })
}

fn to_e7(v: f64) -> i32 {
    (v * 1e7).round() as i32
}

fn from_e7(v: i32) -> f64 {
    f64::from(v) / 1e7
}

/// CoT 類型字串 → V2 列舉；沒有對應時回傳 `Other`（類型字串另放 `cot_type_str`）。
pub fn cot_type_id(cot_type: &str) -> CotType {
    CotType::from_str_name(&format!("CotType_{}", cot_type.replace('-', "_")))
        .unwrap_or(CotType::Other)
}

fn cot_type_string(p: &TakPacketV2) -> String {
    match CotType::try_from(p.cot_type_id) {
        Ok(CotType::Other) | Err(_) => p.cot_type_str.clone(),
        Ok(t) => t
            .as_str_name()
            .trim_start_matches("CotType_")
            .replace('_', "-"),
    }
}

fn stale_ms(now_ms: i64, stale_seconds: u32) -> i64 {
    if stale_seconds == 0 {
        now_ms + DEFAULT_STALE_MS
    } else {
        now_ms + (i64::from(stale_seconds) * 1000).max(MIN_STALE_MS)
    }
}

/// GeoChat 事件 uid：`GeoChat.<寄件者 uid>.<聊天室>.<訊息 id>`。
fn geochat_uid(m: &ChatMessage) -> String {
    let room = match &m.target {
        ChatTarget::All => ALL_CHAT_ROOMS,
        ChatTarget::Direct { uid, .. } => uid.as_str(),
    };
    format!("GeoChat.{}.{}.{}", m.sender_uid, room, m.message_id)
}

fn check_chat(m: &ChatMessage) -> Result<(), MeshError> {
    if m.text.len() > MAX_CHAT_BYTES {
        return Err(MeshError::TooLarge(m.text.len()));
    }
    Ok(())
}

// ---------------------------------------------------------------- V2

/// 自己的位置 → V2 封包（埠 78 線上格式）。
pub fn position_to_v2(p: &PositionReport, me: &SelfInfo) -> Result<Vec<u8>, MeshError> {
    let packet = TakPacketV2 {
        cot_type_id: cot_type_id(SELF_COT_TYPE) as i32,
        how: CotHow::MG as i32,
        callsign: p.callsign.clone(),
        team: me.group.team.mesh_code(),
        role: me.group.role.mesh_code(),
        latitude_i: to_e7(p.lat),
        longitude_i: to_e7(p.lon),
        altitude: p.hae_m.map(|h| h.round() as i32).unwrap_or(0),
        battery: me.battery.unwrap_or(0),
        geo_src: GeoPointSource::Gps as i32,
        alt_src: if p.hae_m.is_some() {
            GeoPointSource::Gps as i32
        } else {
            GeoPointSource::Unspecified as i32
        },
        uid: p.uid.clone(),
        device_callsign: p.callsign.clone(),
        stale_seconds: ((p.stale_ms - p.timestamp_ms).max(0) / 1000) as u32,
        tak_version: me.app_version.clone(),
        tak_platform: "NexTAK".into(),
        endpoint: "*:-1:stcp".into(),
        ..Default::default()
    };
    v2::encode(&packet, SELF_COT_TYPE)
}

/// 聊天 → V2 封包。
pub fn chat_to_v2(
    m: &ChatMessage,
    pos: Option<(f64, f64)>,
    _me: &SelfInfo,
) -> Result<Vec<u8>, MeshError> {
    check_chat(m)?;
    let (lat, lon) = pos.unwrap_or((0.0, 0.0));
    let to = match &m.target {
        ChatTarget::All => None,
        ChatTarget::Direct { uid, .. } => Some(uid.clone()),
    };
    let packet = TakPacketV2 {
        cot_type_id: CotType::BTF as i32,
        how: CotHow::HGIGO as i32,
        callsign: m.sender_callsign.clone(),
        latitude_i: to_e7(lat),
        longitude_i: to_e7(lon),
        uid: geochat_uid(m),
        stale_seconds: 120,
        payload_variant: Some(tak_packet_v2::PayloadVariant::Chat(GeoChat {
            message: m.text.clone(),
            to,
            // 接收端以此重建 `__chat senderCallsign`。
            to_callsign: Some(m.sender_callsign.clone()),
            ..Default::default()
        })),
        ..Default::default()
    };
    v2::encode(&packet, "b-t-f")
}

fn truncate_utf8(s: &str, max: usize) -> String {
    if s.len() <= max {
        return s.to_string();
    }
    let mut end = max;
    while !s.is_char_boundary(end) {
        end -= 1;
    }
    s[..end].to_string()
}

fn route_packet(r: &SharedRoute, points: &[(f64, f64)], truncated: bool) -> TakPacketV2 {
    let (lat0, lon0) = (to_e7(points[0].0), to_e7(points[0].1));
    let last = points.len() - 1;
    let links = points[1..]
        .iter()
        .enumerate()
        .map(|(i, (lat, lon))| route::Link {
            point: Some(CotGeoPoint {
                lat_delta_i: to_e7(*lat) - lat0,
                lon_delta_i: to_e7(*lon) - lon0,
            }),
            // 0 = 航點（終點），1 = 控制點。
            link_type: if i + 1 == last { 0 } else { 1 },
            ..Default::default()
        })
        .collect();
    TakPacketV2 {
        cot_type_id: CotType::BMR as i32,
        how: CotHow::HE as i32,
        callsign: truncate_utf8(&r.name, MAX_ROUTE_NAME_BYTES),
        latitude_i: lat0,
        longitude_i: lon0,
        uid: r.uid.clone(),
        device_callsign: r.owner_uid.clone(),
        stale_seconds: ((r.stale_ms - r.timestamp_ms).max(0) / 1000) as u32,
        remarks: route_progress_remarks(r.eta_ms, r.remaining_m),
        payload_variant: Some(tak_packet_v2::PayloadVariant::Route(Route {
            method: match r.mode {
                TravelMode::Drive => route::Method::Driving,
                TravelMode::Walk => route::Method::Walking,
            } as i32,
            direction: route::Direction::Infil as i32,
            prefix: "CP".into(),
            links,
            truncated,
            ..Default::default()
        })),
        ..Default::default()
    }
}

/// 分享路線 → V2 封包。路線點先由呼叫端簡化；超過封包大小時再平均抽掉中間點，
/// 直到放得下（至少保留起終點）。
pub fn route_to_v2(r: &SharedRoute) -> Result<Vec<u8>, MeshError> {
    if r.points.len() < 2 {
        return Err(MeshError::Malformed("route needs two points"));
    }
    let mut n = r.points.len().min(MAX_ROUTE_POINTS);
    loop {
        let pts = sample(&r.points, n);
        let truncated = n < r.points.len();
        match v2::encode(&route_packet(r, &pts, truncated), "b-m-r") {
            Ok(w) => return Ok(w),
            Err(MeshError::TooLarge(_)) if n > 2 => n -= 1,
            Err(e) => return Err(e),
        }
    }
}

/// 平均取 `n` 個點（含起終點）。
fn sample(points: &[(f64, f64)], n: usize) -> Vec<(f64, f64)> {
    if points.len() <= n {
        return points.to_vec();
    }
    let step = (points.len() - 1) as f64 / (n - 1) as f64;
    (0..n)
        .map(|i| points[((i as f64 * step).round() as usize).min(points.len() - 1)])
        .collect()
}

/// 自己放的標記 → V2 封包（2525 地面單位符號、名稱、備註、建立者）。
pub fn marker_to_v2(m: &MapMarker) -> Result<Vec<u8>, MeshError> {
    if !m.is_valid() {
        return Err(MeshError::Malformed("marker"));
    }
    let cot_type = m.affiliation.cot_type();
    let id = cot_type_id(cot_type);
    let remarks = truncate_utf8(&m.remarks, MAX_CHAT_BYTES);
    let packet = TakPacketV2 {
        cot_type_id: id as i32,
        cot_type_str: if id == CotType::Other {
            cot_type.into()
        } else {
            String::new()
        },
        how: CotHow::HGIGO as i32,
        callsign: m.name.clone(),
        latitude_i: to_e7(m.lat),
        longitude_i: to_e7(m.lon),
        uid: m.uid.clone(),
        stale_seconds: ((m.stale_ms - m.timestamp_ms).max(0) / 1000) as u32,
        remarks,
        payload_variant: Some(tak_packet_v2::PayloadVariant::Marker(Marker {
            kind: crate::proto::marker::Kind::Symbol2525 as i32,
            parent_uid: m.creator_uid.clone(),
            parent_type: SELF_COT_TYPE.into(),
            parent_callsign: m.creator_callsign.clone(),
            ..Default::default()
        })),
        ..Default::default()
    };
    v2::encode(&packet, cot_type)
}

/// 刪除（例如抵達後撤除路線）→ V2 封包。`target_type` 為被刪除物件的 CoT 類型。
pub fn delete_to_v2(
    own_uid: &str,
    target_uid: &str,
    target_type: &str,
) -> Result<Vec<u8>, MeshError> {
    let detail = format!(
        "<link uid=\"{target_uid}\" relation=\"none\" type=\"{target_type}\"/><__forcedelete/>"
    );
    let packet = TakPacketV2 {
        cot_type_id: CotType::TXDD as i32,
        how: CotHow::HGIGO as i32,
        uid: format!("{own_uid}-del-{target_uid}"),
        stale_seconds: 20,
        payload_variant: Some(tak_packet_v2::PayloadVariant::RawDetail(
            detail.into_bytes(),
        )),
        ..Default::default()
    };
    v2::encode(&packet, "t-x-d-d")
}

fn emergency_type(kind: EmergencyKind, cancelled: bool) -> emergency_alert::Type {
    use emergency_alert::Type as T;
    if cancelled {
        return T::Cancel;
    }
    match kind {
        EmergencyKind::Alert911 => T::Alert911,
        EmergencyKind::RingTheBell => T::RingTheBell,
        EmergencyKind::InContact => T::InContact,
        EmergencyKind::GeoFenceBreached => T::GeoFenceBreached,
        EmergencyKind::Custom => T::Custom,
    }
}

/// 緊急警報或取消 → V2 封包（`EmergencyAlert`）。
pub fn emergency_to_v2(a: &EmergencyAlert) -> Result<Vec<u8>, MeshError> {
    if !a.is_valid() {
        return Err(MeshError::Malformed("emergency"));
    }
    let cot_type = if a.cancelled {
        EMERGENCY_CANCEL_TYPE
    } else {
        a.kind.cot_type()
    };
    let id = cot_type_id(cot_type);
    let packet = TakPacketV2 {
        cot_type_id: id as i32,
        cot_type_str: if id == CotType::Other {
            cot_type.into()
        } else {
            String::new()
        },
        how: CotHow::MG as i32,
        // 長呼號截短，確保求救一定放得進一個 LoRa 封包。
        callsign: truncate_utf8(&a.callsign, 40),
        latitude_i: to_e7(a.lat),
        longitude_i: to_e7(a.lon),
        uid: a.uid.clone(),
        stale_seconds: ((a.stale_ms - a.timestamp_ms).max(0) / 1000) as u32,
        payload_variant: Some(tak_packet_v2::PayloadVariant::Emergency(
            crate::proto::EmergencyAlert {
                r#type: emergency_type(a.kind, a.cancelled) as i32,
                authoring_uid: a.author_uid.clone(),
                // 取消對象就是封包 uid，不重複帶（省空間）。
                cancel_reference_uid: String::new(),
            },
        )),
        ..Default::default()
    };
    v2::encode(&packet, cot_type)
}

fn emergency_from_v2(p: &TakPacketV2, cot_type: &str, now_ms: i64) -> Option<EmergencyAlert> {
    use emergency_alert::Type as T;
    let typed = match &p.payload_variant {
        Some(tak_packet_v2::PayloadVariant::Emergency(e)) => Some(e),
        _ => None,
    };
    let t = typed.and_then(|e| T::try_from(e.r#type).ok());
    let cancelled = cot_type == EMERGENCY_CANCEL_TYPE || t == Some(T::Cancel);
    let kind = match t {
        Some(T::Alert911) => Some(EmergencyKind::Alert911),
        Some(T::RingTheBell) => Some(EmergencyKind::RingTheBell),
        Some(T::InContact) => Some(EmergencyKind::InContact),
        Some(T::GeoFenceBreached) => Some(EmergencyKind::GeoFenceBreached),
        Some(T::Custom) => Some(EmergencyKind::Custom),
        _ => EmergencyKind::from_cot_type(cot_type),
    }
    .or(cancelled.then_some(EmergencyKind::Alert911))?;
    let author_uid = typed
        .map(|e| e.authoring_uid.clone())
        .filter(|u| !u.is_empty())
        .unwrap_or_else(|| p.uid.trim_end_matches("-9-1-1").to_string());
    let uid = typed
        .map(|e| e.cancel_reference_uid.clone())
        .filter(|u| cancelled && !u.is_empty())
        .unwrap_or_else(|| p.uid.clone());
    if uid.is_empty() {
        return None;
    }
    Some(EmergencyAlert {
        uid,
        callsign: if p.callsign.is_empty() {
            author_uid.clone()
        } else {
            p.callsign.clone()
        },
        author_uid,
        kind,
        cancelled,
        lat: from_e7(p.latitude_i),
        lon: from_e7(p.longitude_i),
        timestamp_ms: now_ms,
        stale_ms: stale_ms(now_ms, p.stale_seconds),
    })
}

/// 演練事件 → V2 封包（原始 detail，未壓縮時也在 Meshtastic 封包上限內）。
pub fn exercise_to_v2(_own_uid: &str, e: &ExerciseEvent) -> Result<Vec<u8>, MeshError> {
    if !e.is_valid() {
        return Err(MeshError::Malformed("exercise"));
    }
    let encode = |e: &ExerciseEvent| {
        let packet = TakPacketV2 {
            cot_type_id: CotType::Other as i32,
            cot_type_str: EXERCISE_COT_TYPE.into(),
            how: CotHow::HGIGO as i32,
            // 封包 uid 與外層 `<__nextak>` 在 Mesh 上省略（接收端只找 `<ex …/>`），
            // 讓含裁判簽章的事件放得進一個封包。
            uid: "ex".into(),
            stale_seconds: 120,
            payload_variant: Some(tak_packet_v2::PayloadVariant::RawDetail(
                e.to_detail().into_bytes(),
            )),
            ..Default::default()
        };
        v2::encode(&packet, EXERCISE_COT_TYPE)
    };
    match encode(e) {
        // 目標名稱不在簽章內，放不下時逐步截短，最後省略。
        Err(MeshError::TooLarge(_)) if e.name.is_some() => {
            let full = e.name.clone().unwrap_or_default();
            let mut len = full.len();
            while len > 4 {
                len -= 4;
                let short = ExerciseEvent {
                    name: Some(full[..len].to_string()),
                    ..e.clone()
                };
                if let Ok(w) = encode(&short) {
                    return Ok(w);
                }
            }
            encode(&ExerciseEvent {
                name: None,
                ..e.clone()
            })
        }
        r => r,
    }
}

fn link_uid_in(detail: &[u8]) -> Option<String> {
    let s = std::str::from_utf8(detail).ok()?;
    let i = s.find("<link ")?;
    let rest = &s[i..];
    let j = rest.find("uid=")? + 4;
    let q = rest[j..].chars().next()?;
    if q != '"' && q != '\'' {
        return None;
    }
    let body = &rest[j + 1..];
    let end = body.find(q)?;
    Some(body[..end].to_string())
}

fn route_from_v2(p: &TakPacketV2, r: &Route, now_ms: i64) -> Option<SharedRoute> {
    if p.uid.is_empty() {
        return None;
    }
    let mut points = vec![(from_e7(p.latitude_i), from_e7(p.longitude_i))];
    for l in &r.links {
        let g = l.point.as_ref()?;
        points.push((
            from_e7(p.latitude_i.saturating_add(g.lat_delta_i)),
            from_e7(p.longitude_i.saturating_add(g.lon_delta_i)),
        ));
    }
    if points.len() < 2
        || points
            .iter()
            .any(|(la, lo)| la.abs() > 90.0 || lo.abs() > 180.0)
    {
        return None;
    }
    let (eta_ms, remaining_m) = parse_route_progress_remarks(&p.remarks, now_ms);
    Some(SharedRoute {
        uid: p.uid.clone(),
        name: p.callsign.clone(),
        owner_uid: p.device_callsign.clone(),
        owner_callsign: String::new(),
        mode: if r.method == route::Method::Driving as i32 {
            TravelMode::Drive
        } else {
            TravelMode::Walk
        },
        points,
        eta_ms,
        remaining_m,
        timestamp_ms: now_ms,
        stale_ms: stale_ms(now_ms, p.stale_seconds),
    })
}

/// V2 封包 → NexTAK 內容。不支援或不需顯示的內容（回條、沒有座標的物件）回傳 None。
pub fn from_v2(p: &TakPacketV2, now_ms: i64) -> Option<TakItem> {
    let cot_type = cot_type_string(p);
    if cot_type == "t-x-d-d" {
        let target = match &p.payload_variant {
            Some(tak_packet_v2::PayloadVariant::RawDetail(d)) => link_uid_in(d),
            _ => None,
        };
        return target.filter(|u| !u.is_empty()).map(TakItem::Removed);
    }
    if cot_type.starts_with("b-a-")
        || matches!(
            p.payload_variant,
            Some(tak_packet_v2::PayloadVariant::Emergency(_))
        )
    {
        return emergency_from_v2(p, &cot_type, now_ms).map(TakItem::Emergency);
    }
    if cot_type == EXERCISE_COT_TYPE {
        return match &p.payload_variant {
            Some(tak_packet_v2::PayloadVariant::RawDetail(d)) => std::str::from_utf8(d)
                .ok()
                .and_then(ExerciseEvent::from_detail)
                .map(TakItem::Exercise),
            _ => None,
        };
    }
    match &p.payload_variant {
        Some(tak_packet_v2::PayloadVariant::Route(r)) => {
            route_from_v2(p, r, now_ms).map(TakItem::Route)
        }
        Some(tak_packet_v2::PayloadVariant::Chat(c)) => {
            if c.receipt_type != ReceiptType::None as i32 || c.message.is_empty() {
                return None;
            }
            let mut parts = p.uid.splitn(4, '.');
            let (sender_uid, room, message_id) =
                match (parts.next(), parts.next(), parts.next(), parts.next()) {
                    (Some("GeoChat"), Some(s), Some(r), Some(id)) => {
                        (s.to_string(), r.to_string(), id.to_string())
                    }
                    _ => (
                        p.device_callsign.clone(),
                        c.to.clone().unwrap_or_else(|| ALL_CHAT_ROOMS.into()),
                        p.uid.clone(),
                    ),
                };
            let sender_callsign = c
                .to_callsign
                .clone()
                .filter(|s| !s.is_empty())
                .unwrap_or_else(|| p.callsign.clone());
            let target = if room == ALL_CHAT_ROOMS {
                ChatTarget::All
            } else {
                ChatTarget::Direct {
                    callsign: room.clone(),
                    uid: room,
                }
            };
            Some(TakItem::Chat(ChatMessage {
                message_id,
                sender_callsign: if sender_callsign.is_empty() {
                    sender_uid.clone()
                } else {
                    sender_callsign
                },
                sender_uid,
                target,
                text: c.message.clone(),
                timestamp_ms: now_ms,
            }))
        }
        None | Some(tak_packet_v2::PayloadVariant::Marker(_)) => {
            if !cot_type.starts_with("a-") && !cot_type.starts_with("b-m-p") {
                return None;
            }
            if p.uid.is_empty() || (p.latitude_i == 0 && p.longitude_i == 0) {
                return None;
            }
            let report = PositionReport {
                uid: p.uid.clone(),
                callsign: if p.callsign.is_empty() {
                    p.uid.clone()
                } else {
                    p.callsign.clone()
                },
                lat: from_e7(p.latitude_i),
                lon: from_e7(p.longitude_i),
                hae_m: (p.altitude != 0).then_some(f64::from(p.altitude)),
                accuracy_m: None,
                timestamp_ms: now_ms,
                stale_ms: stale_ms(now_ms, p.stale_seconds),
            };
            if !report.is_valid() {
                return None;
            }
            // 沒有 payload 的 a- 類型是 PLI：有通訊端點的人員。
            let is_contact = p.payload_variant.is_none() && cot_type.starts_with("a-");
            Some(TakItem::Unit {
                report,
                is_contact,
                cot_type,
                group: if is_contact {
                    mesh_group(p.team, p.role)
                } else {
                    None
                },
                remarks: Some(p.remarks.clone()).filter(|r| !r.trim().is_empty()),
            })
        }
        _ => None,
    }
}

// ---------------------------------------------------------------- V1

/// V1 寄件者欄位可能夾帶訊息 id：`<uid>|<訊息 id>`。
fn split_device_callsign(s: &str) -> (String, Option<String>) {
    match s.split_once('|') {
        Some((uid, id)) if !id.is_empty() => (uid.to_string(), Some(id.to_string())),
        Some((uid, _)) => (uid.to_string(), None),
        None => (s.to_string(), None),
    }
}

/// 自己的位置 → V1 封包（埠 72，protobuf）。
pub fn position_to_v1(p: &PositionReport, me: &SelfInfo) -> Vec<u8> {
    use prost::Message;
    TakPacket {
        is_compressed: false,
        contact: Some(Contact {
            callsign: p.callsign.clone(),
            device_callsign: p.uid.clone(),
        }),
        group: Some(Group {
            role: me.group.role.mesh_code(),
            team: me.group.team.mesh_code(),
        }),
        status: Some(Status {
            battery: me.battery.unwrap_or(0),
        }),
        payload_variant: Some(tak_packet::PayloadVariant::Pli(Pli {
            latitude_i: to_e7(p.lat),
            longitude_i: to_e7(p.lon),
            altitude: p.hae_m.map(|h| h.round() as i32).unwrap_or(0),
            speed: 0,
            course: 0,
        })),
    }
    .encode_to_vec()
}

/// 聊天 → V1 封包。
pub fn chat_to_v1(m: &ChatMessage) -> Result<Vec<u8>, MeshError> {
    use prost::Message;
    check_chat(m)?;
    let to = match &m.target {
        ChatTarget::All => ALL_CHAT_ROOMS.to_string(),
        ChatTarget::Direct { uid, .. } => uid.clone(),
    };
    Ok(TakPacket {
        is_compressed: false,
        contact: Some(Contact {
            callsign: m.sender_callsign.clone(),
            device_callsign: format!("{}|{}", m.sender_uid, m.message_id),
        }),
        group: None,
        status: None,
        payload_variant: Some(tak_packet::PayloadVariant::Chat(GeoChat {
            message: m.text.clone(),
            to: Some(to),
            ..Default::default()
        })),
    }
    .encode_to_vec())
}

/// V1 封包 → NexTAK 內容。`fallback_id` 用於對方沒有夾帶訊息 id 的聊天。
pub fn from_v1(p: &TakPacket, now_ms: i64, fallback_id: &str) -> Option<TakItem> {
    let contact = p.contact.clone().unwrap_or_default();
    let (uid, msg_id) = split_device_callsign(&contact.device_callsign);
    let callsign = if contact.callsign.is_empty() {
        uid.clone()
    } else {
        contact.callsign.clone()
    };
    if uid.is_empty() {
        return None;
    }
    match &p.payload_variant {
        Some(tak_packet::PayloadVariant::Pli(pli)) => {
            let report = PositionReport {
                uid,
                callsign,
                lat: from_e7(pli.latitude_i),
                lon: from_e7(pli.longitude_i),
                hae_m: (pli.altitude != 0).then_some(f64::from(pli.altitude)),
                accuracy_m: None,
                timestamp_ms: now_ms,
                stale_ms: now_ms + DEFAULT_STALE_MS,
            };
            (report.is_valid() && (pli.latitude_i != 0 || pli.longitude_i != 0)).then_some(
                TakItem::Unit {
                    report,
                    is_contact: true,
                    cot_type: SELF_COT_TYPE.into(),
                    group: p.group.as_ref().and_then(|g| mesh_group(g.team, g.role)),
                    remarks: None,
                },
            )
        }
        Some(tak_packet::PayloadVariant::Chat(c)) => {
            // 已讀／送達回條（`ACK:D:<id>`、`ACK:R:<id>`）不顯示。
            if c.message.is_empty() || c.message.starts_with("ACK:") {
                return None;
            }
            let to = c.to.clone().unwrap_or_else(|| ALL_CHAT_ROOMS.into());
            let target = if to == ALL_CHAT_ROOMS {
                ChatTarget::All
            } else {
                ChatTarget::Direct {
                    callsign: c.to_callsign.clone().unwrap_or_else(|| to.clone()),
                    uid: to,
                }
            };
            Some(TakItem::Chat(ChatMessage {
                message_id: msg_id.unwrap_or_else(|| fallback_id.to_string()),
                sender_uid: uid,
                sender_callsign: callsign,
                target,
                text: c.message.clone(),
                timestamp_ms: now_ms,
            }))
        }
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::proto::{MemberRole, Team};

    /// NexTAK 的隊伍與職務編號必須和 Meshtastic TAK 模組的列舉值相同。
    #[test]
    fn team_codes_match_protobuf() {
        for t in TeamColor::ALL {
            let p = Team::try_from(t.mesh_code()).unwrap();
            assert_eq!(
                p.as_str_name().replace('_', "").to_lowercase(),
                t.tak_name().replace(' ', "").to_lowercase()
            );
        }
        for r in TeamRole::ALL {
            let p = MemberRole::try_from(r.mesh_code()).unwrap();
            assert_eq!(
                p.as_str_name().replace('_', "").to_lowercase(),
                r.tak_name().replace(' ', "").to_lowercase()
            );
        }
        assert_eq!(mesh_group(0, 1), None);
        assert_eq!(
            mesh_group(Team::Red as i32, MemberRole::Medic as i32),
            Some(TeamGroup {
                team: TeamColor::Red,
                role: TeamRole::Medic
            })
        );
    }

    fn route(n: usize) -> SharedRoute {
        SharedRoute {
            uid: "NEXTAK-ROUTE-0123456789abcdef".into(),
            name: "ALPHA nav".into(),
            owner_uid: "NEXTAK-0123456789abcdef".into(),
            owner_callsign: "ALPHA".into(),
            mode: TravelMode::Drive,
            points: (0..n)
                .map(|i| (25.0 + i as f64 * 0.0013, 121.5 + (i % 3) as f64 * 0.0021))
                .collect(),
            eta_ms: Some(1_767_274_920_000),
            remaining_m: Some(3240.0),
            timestamp_ms: 1_767_273_000_000,
            stale_ms: 1_767_276_000_000,
        }
    }

    #[test]
    fn route_roundtrip_v2_fits_one_packet() {
        let r = route(40);
        let wire = route_to_v2(&r).unwrap();
        assert!(wire.len() <= v2::MAX_WIRE_BYTES);
        let p = v2::decode(&wire).unwrap();
        let Some(TakItem::Route(back)) = from_v2(&p, r.timestamp_ms) else {
            panic!("not a route");
        };
        assert_eq!(back.uid, r.uid);
        assert_eq!(back.mode, TravelMode::Drive);
        assert!(back.points.len() >= 2 && back.points.len() <= MAX_ROUTE_POINTS);
        let (a, b) = (back.points[0], *back.points.last().unwrap());
        assert!((a.0 - r.points[0].0).abs() < 1e-6);
        assert!((b.0 - r.points.last().unwrap().0).abs() < 1e-6);
        assert_eq!(back.eta_ms, r.eta_ms);
        assert_eq!(back.remaining_m, Some(3200.0));
        assert_eq!(back.owner_uid, r.owner_uid);
        let Some(tak_packet_v2::PayloadVariant::Route(rt)) = &p.payload_variant else {
            panic!()
        };
        assert!(rt.truncated);
    }

    #[test]
    fn short_route_not_truncated() {
        let r = route(3);
        let p = v2::decode(&route_to_v2(&r).unwrap()).unwrap();
        let Some(TakItem::Route(back)) = from_v2(&p, r.timestamp_ms) else {
            panic!()
        };
        assert_eq!(back.points.len(), 3);
        assert!(route_to_v2(&route(1)).is_err());
    }

    #[test]
    fn delete_roundtrip_v2() {
        let wire = delete_to_v2("NEXTAK-ME", "NEXTAK-ROUTE-1", "b-m-r").unwrap();
        let p = v2::decode(&wire).unwrap();
        assert_eq!(
            from_v2(&p, 0),
            Some(TakItem::Removed("NEXTAK-ROUTE-1".into()))
        );
    }
}
