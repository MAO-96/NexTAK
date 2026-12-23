//! CoT 編解碼測試。測試資料為手寫合成資料（虛構 uid、呼號與座標），不含實機錄製內容。

use nextak_model::{PositionReport, TeamColor, TeamGroup, TeamRole};
use nextak_tak::cot::{format_time, UNKNOWN_ERROR};
use nextak_tak::mapping::{
    cot_group, cot_to_position, position_to_cot, position_to_cot_with, track_between, Track,
};
use nextak_tak::{CotError, CotEvent};

const SAMPLE: &str = r#"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<event version="2.0" uid="TEST-UID-0001" type="a-f-G-U-C" how="m-g"
       time="2026-01-01T00:00:00.000Z" start="2026-01-01T00:00:00.000Z" stale="2026-01-01T00:05:00.000Z">
  <point lat="25.0330" lon="121.5654" hae="12.5" ce="4.0" le="9999999.0"/>
  <detail>
    <contact callsign="ALPHA-1" endpoint="*:-1:stcp"/>
    <__group name="Cyan" role="Team Member"/>
    <unknown_vendor_ext a="1"><nested>text &amp; more</nested></unknown_vendor_ext>
  </detail>
</event>"#;

#[test]
fn decode_sample() {
    let e = CotEvent::from_xml(SAMPLE).unwrap();
    assert_eq!(e.version, "2.0");
    assert_eq!(e.uid, "TEST-UID-0001");
    assert_eq!(e.cot_type, "a-f-G-U-C");
    assert_eq!(e.how, "m-g");
    assert_eq!(format_time(&e.time), "2026-01-01T00:00:00.000Z");
    assert_eq!(format_time(&e.stale), "2026-01-01T00:05:00.000Z");
    assert_eq!(e.point.lat, 25.0330);
    assert_eq!(e.point.lon, 121.5654);
    assert_eq!(e.point.hae, 12.5);
    assert_eq!(e.point.ce, 4.0);
    assert_eq!(e.point.le, UNKNOWN_ERROR);
    assert_eq!(e.callsign().as_deref(), Some("ALPHA-1"));
}

#[test]
fn unknown_detail_is_preserved_through_roundtrip() {
    let e = CotEvent::from_xml(SAMPLE).unwrap();
    assert!(e
        .detail_xml
        .contains("<__group name=\"Cyan\" role=\"Team Member\"/>"));
    assert!(e.detail_xml.contains("<nested>text &amp; more</nested>"));
    let again = CotEvent::from_xml(&e.to_xml()).unwrap();
    assert_eq!(again, e);
}

#[test]
fn encode_then_decode_is_identity() {
    let e = CotEvent::from_xml(SAMPLE).unwrap();
    let xml = e.to_xml();
    assert!(xml.starts_with("<?xml"));
    assert!(xml.contains(r#"time="2026-01-01T00:00:00.000Z""#));
    assert_eq!(CotEvent::from_xml(&xml).unwrap(), e);
}

#[test]
fn empty_and_missing_detail() {
    let base = r#"<event version="2.0" uid="X" type="a-f-G" how="h-e" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2026-01-01T00:01:00Z"><point lat="1" lon="2" hae="0" ce="0" le="0"/>"#;
    let self_closing = format!("{base}<detail/></event>");
    let missing = format!("{base}</event>");
    for xml in [self_closing, missing] {
        let e = CotEvent::from_xml(&xml).unwrap();
        assert_eq!(e.detail_xml, "");
        assert_eq!(e.callsign(), None);
        assert!(e.to_xml().contains("<detail/>"));
    }
}

#[test]
fn timezone_offset_is_normalised_to_utc() {
    let xml = r#"<event version="2.0" uid="X" type="a-f-G" how="h-e" time="2026-01-01T08:00:00+08:00" start="2026-01-01T08:00:00+08:00" stale="2026-01-01T08:01:00+08:00"><point lat="1" lon="2"/></event>"#;
    let e = CotEvent::from_xml(xml).unwrap();
    assert_eq!(format_time(&e.time), "2026-01-01T00:00:00.000Z");
    assert_eq!(e.point.hae, UNKNOWN_ERROR);
}

#[test]
fn special_characters_are_escaped() {
    let p = PositionReport {
        uid: "uid<&>\"".into(),
        callsign: "A&B <\"1\">".into(),
        lat: -33.5,
        lon: 151.25,
        hae_m: None,
        accuracy_m: Some(3.0),
        battery: None,
        timestamp_ms: 1_767_225_600_000,
        stale_ms: 1_767_225_660_000,
    };
    let xml = position_to_cot(&p).unwrap().to_xml();
    assert!(!xml.contains("A&B"));
    let back = cot_to_position(&CotEvent::from_xml(&xml).unwrap());
    assert_eq!(back, p);
}

#[test]
fn position_roundtrip() {
    let p = PositionReport {
        uid: "NEXTAK-TEST-1".into(),
        callsign: "BRAVO".into(),
        lat: 23.5,
        lon: 120.9,
        hae_m: Some(100.25),
        accuracy_m: None,
        battery: None,
        timestamp_ms: 1_767_225_600_123,
        stale_ms: 1_767_225_900_123,
    };
    let cot = position_to_cot(&p).unwrap();
    assert_eq!(cot.cot_type, "a-f-G-U-C");
    assert_eq!(cot.how, "m-g");
    assert_eq!(cot.point.ce, UNKNOWN_ERROR);
    assert_eq!(
        cot_to_position(&CotEvent::from_xml(&cot.to_xml()).unwrap()),
        p
    );
}

#[test]
fn callsign_falls_back_to_uid() {
    let xml = r#"<event version="2.0" uid="ONLY-UID" type="a-f-G" how="h-e" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2026-01-01T00:01:00Z"><point lat="1" lon="2"/><detail><remarks>hi</remarks></detail></event>"#;
    assert_eq!(
        cot_to_position(&CotEvent::from_xml(xml).unwrap()).callsign,
        "ONLY-UID"
    );
}

#[test]
fn errors() {
    let ok_head = r#"version="2.0" type="a-f-G" how="h-e" time="2026-01-01T00:00:00Z" start="2026-01-01T00:00:00Z" stale="2026-01-01T00:01:00Z""#;
    assert_eq!(CotEvent::from_xml("<foo/>"), Err(CotError::MissingEvent));
    assert_eq!(CotEvent::from_xml(""), Err(CotError::MissingEvent));
    assert_eq!(
        CotEvent::from_xml(&format!(
            r#"<event {ok_head}><point lat="1" lon="2"/></event>"#
        )),
        Err(CotError::MissingAttribute("uid"))
    );
    assert_eq!(
        CotEvent::from_xml(&format!(r#"<event uid="X" {ok_head}></event>"#)),
        Err(CotError::MissingPoint)
    );
    assert!(matches!(
        CotEvent::from_xml(&format!(
            r#"<event uid="X" {ok_head}><point lat="91" lon="2"/></event>"#
        )),
        Err(CotError::InvalidValue { name: "lat", .. })
    ));
    assert!(matches!(
        CotEvent::from_xml(&format!(
            r#"<event uid="X" {ok_head}><point lat="abc" lon="2"/></event>"#
        )),
        Err(CotError::InvalidValue { name: "lat", .. })
    ));
    assert!(matches!(
        CotEvent::from_xml(
            r#"<event uid="X" type="t" time="nope" start="2026-01-01T00:00:00Z" stale="2026-01-01T00:01:00Z"><point lat="1" lon="2"/></event>"#
        ),
        Err(CotError::InvalidValue { name: "time", .. })
    ));
    assert!(matches!(
        CotEvent::from_xml(&format!(
            r#"<event uid="X" {ok_head}><point lat="1" lon="2"/>"#
        )),
        Err(CotError::Xml(_))
    ));
}

#[test]
fn invalid_position_is_rejected() {
    let p = PositionReport {
        uid: "X".into(),
        callsign: "X".into(),
        lat: 100.0,
        lon: 0.0,
        hae_m: None,
        accuracy_m: None,
        battery: None,
        timestamp_ms: 0,
        stale_ms: 0,
    };
    assert!(position_to_cot(&p).is_err());
    assert!(position_to_cot(&PositionReport {
        lat: 0.0,
        uid: String::new(),
        ..p
    })
    .is_err());
}

/// 實機錄製（去識別化）的 ATAK GeoChat：可解碼、detail 原樣保留、重新編碼後再解碼結果一致。
#[test]
fn decode_sanitized_atak_geochat() {
    let raw = include_str!("../../../tests/fixtures/atak/geochat-all-chat-rooms.sanitized.cot.xml");
    let start = raw.find("<event").unwrap();
    let e = CotEvent::from_xml(&raw[start..]).unwrap();
    assert_eq!(e.cot_type, "b-t-f");
    assert!(e
        .uid
        .starts_with("GeoChat.ANDROID-0000000000000001.All Chat Rooms."));
    assert!(e.detail_xml.contains("id=\"All Chat Rooms\""));
    assert!(e.detail_xml.contains("chatroom=\"所有聊天室\""));
    assert!(e.detail_xml.contains(">reply from atak</remarks>"));
    let again = CotEvent::from_xml(&e.to_xml()).unwrap();
    assert_eq!(again, e);
}

/// 實機錄製（去識別化）的 ATAK 私訊回覆：中文內文、收件人 uid 正確保留。
#[test]
fn decode_sanitized_atak_direct_chat() {
    let raw = include_str!("../../../tests/fixtures/atak/geochat-direct.sanitized.cot.xml");
    let start = raw.find("<event").unwrap();
    let e = CotEvent::from_xml(&raw[start..]).unwrap();
    assert_eq!(e.cot_type, "b-t-f");
    assert!(e.detail_xml.contains("id=\"NEXTAK-SMOKE-FIXED\""));
    assert!(e.detail_xml.contains("to=\"NEXTAK-SMOKE-FIXED\""));
    assert!(e.detail_xml.contains(">收到 中文回覆3</remarks>"));
    assert!(e.start < e.time, "原始封包 start 早於 time");
    assert_eq!(CotEvent::from_xml(&e.to_xml()).unwrap(), e);
}

fn pli(lat: f64, lon: f64, t: i64) -> PositionReport {
    PositionReport {
        uid: "NEXTAK-TEST-2".into(),
        callsign: "CHARLIE".into(),
        lat,
        lon,
        hae_m: Some(50.0),
        accuracy_m: Some(4.0),
        battery: None,
        timestamp_ms: t,
        stale_ms: t + 120_000,
    }
}

/// TAK 用戶端把對方列為「使用者」（隊伍色圓點、聯絡人、可私訊）所需的 detail 欄位。
#[test]
fn self_pli_has_user_detail() {
    let e = position_to_cot_with(
        &pli(23.5, 120.9, 1_767_225_600_000),
        Some(Track {
            course_deg: 90.0,
            speed_mps: 1.5,
        }),
        TeamGroup::default(),
    )
    .unwrap();
    let d = &e.detail_xml;
    assert!(d.contains("<contact callsign=\"CHARLIE\" endpoint=\"*:-1:stcp\"/>"));
    assert!(d.contains("<__group name=\"Cyan\" role=\"Team Member\"/>"));
    assert!(d.contains("<takv platform=\"NexTAK\""));
    assert!(d.contains("<uid Droid=\"CHARLIE\"/>"));
    assert!(d.contains("<precisionlocation geopointsrc=\"GPS\" altsrc=\"GPS\"/>"));
    assert!(d.contains("<track course=\"90.0\" speed=\"1.50\"/>"));
    // 經 XML 來回後仍可解析，呼號不變。
    let back = CotEvent::from_xml(&e.to_xml()).unwrap();
    assert_eq!(back.callsign().as_deref(), Some("CHARLIE"));
    assert!(!position_to_cot(&pli(23.5, 120.9, 0))
        .unwrap()
        .detail_xml
        .contains("<track"));
}

#[test]
fn track_from_two_fixes() {
    let a = pli(25.0, 121.5, 1_000_000);
    // 往北約 111 公尺，10 秒。
    let b = pli(25.001, 121.5, 1_010_000);
    let t = track_between(&a, &b, 0.0).unwrap();
    assert!(t.course_deg < 0.5 || t.course_deg > 359.5, "{t:?}");
    assert!((t.speed_mps - 11.1).abs() < 0.2, "{t:?}");
    // 往東。
    let c = pli(25.0, 121.501, 1_010_000);
    let t = track_between(&a, &c, 0.0).unwrap();
    assert!((t.course_deg - 90.0).abs() < 0.5, "{t:?}");
    // 靜止：速度 0、方向沿用。
    let t = track_between(&a, &pli(25.0, 121.5, 1_005_000), 42.0).unwrap();
    assert_eq!(
        t,
        Track {
            course_deg: 42.0,
            speed_mps: 0.0
        }
    );
    // 時間沒前進。
    assert!(track_between(&b, &a, 0.0).is_none());
}

/// 自己設定的隊伍色與職務寫進 `<__group>`，接收端可解回。
#[test]
fn team_group_roundtrip() {
    let g = TeamGroup {
        team: TeamColor::DarkBlue,
        role: TeamRole::Medic,
    };
    let e = position_to_cot_with(&pli(23.5, 120.9, 1_767_225_600_000), None, g).unwrap();
    assert!(e
        .detail_xml
        .contains("<__group name=\"Dark Blue\" role=\"Medic\"/>"));
    let back = CotEvent::from_xml(&e.to_xml()).unwrap();
    assert_eq!(cot_group(&back), Some(g));
    let plain = position_to_cot(&pli(23.5, 120.9, 1_767_225_600_000)).unwrap();
    let mut marker = plain.clone();
    marker.detail_xml = String::new();
    assert_eq!(cot_group(&marker), None);
}
