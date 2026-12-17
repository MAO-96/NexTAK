//! Meshtastic 協定測試：TAKPacket-SDK 測試資料（`tests/fixtures/mesh/takpacket-sdk/`）、
//! V1／V2 往返、電台握手與頻道設定。

use nextak_mesh::proto::{
    self, admin_message, config, from_radio, mesh_packet, to_radio, AdminMessage, ChannelSet,
    ChannelSettings, FromRadio, MeshPacket, PortNum, TakPacket, TakPacketV2, ToRadio,
};
use nextak_mesh::{
    channel_url, tak, v2, JoinMode, MeshError, MeshEvent, MeshSession, SelfInfo, TakItem,
};
use nextak_model::{ChatMessage, ChatTarget, PositionReport, TeamColor, TeamGroup, TeamRole};
use prost::Message;

const NOW: i64 = 1_767_225_600_000;

fn fixture(name: &str) -> Vec<u8> {
    let p = format!(
        "{}/../../tests/fixtures/mesh/takpacket-sdk/{name}",
        env!("CARGO_MANIFEST_DIR")
    );
    std::fs::read(&p).unwrap_or_else(|e| panic!("{p}: {e}"))
}

fn me() -> SelfInfo {
    SelfInfo {
        uid: "NEXTAK-0000000000000001".into(),
        callsign: "ALPHA".into(),
        battery: Some(80),
        app_version: "0.1.0".into(),
        group: TeamGroup {
            team: TeamColor::Green,
            role: TeamRole::TeamLead,
        },
    }
}

fn position() -> PositionReport {
    PositionReport {
        uid: "NEXTAK-0000000000000001".into(),
        callsign: "ALPHA".into(),
        lat: 25.0330,
        lon: 121.5654,
        hae_m: Some(12.0),
        accuracy_m: Some(5.0),
        timestamp_ms: NOW,
        stale_ms: NOW + 300_000,
    }
}

fn chat(target: ChatTarget) -> ChatMessage {
    ChatMessage {
        message_id: "0f8fad5b-d9cb-469f-a165-70867728950e".into(),
        sender_uid: "NEXTAK-0000000000000001".into(),
        sender_callsign: "ALPHA".into(),
        target,
        text: "到達集合點".into(),
        timestamp_ms: NOW,
    }
}

// ------------------------------------------------------------ SDK 測試資料

#[test]
fn sdk_golden_wire_decodes_to_sdk_protobuf() {
    for name in [
        "pli_basic",
        "pli_full",
        "geochat_broadcast",
        "geochat_dm",
        "geochat_simple",
        "marker_spot",
    ] {
        let wire = fixture(&format!("{name}.bin"));
        let expected = TakPacketV2::decode(fixture(&format!("{name}.pb")).as_slice()).unwrap();
        assert_eq!(v2::decode(&wire).unwrap(), expected, "{name}");
    }
}

#[test]
fn sdk_pli_maps_to_contact() {
    let p = v2::decode(&fixture("pli_full.bin")).unwrap();
    let Some(TakItem::Unit {
        report,
        is_contact,
        cot_type,
        group,
        ..
    }) = tak::from_v2(&p, NOW)
    else {
        panic!("expected unit");
    };
    assert!(is_contact);
    assert!(group.is_some(), "SDK PLI carries a team");
    assert_eq!(cot_type, "a-f-G-U-C");
    assert_eq!(report.uid, "ANDROID-0000000000000002");
    assert_eq!(report.callsign, "TESTNODE-01");
    assert!((report.lat - 33.1290).abs() < 1e-6);
    assert!((report.lon + 107.2534).abs() < 1e-6);
    assert!(report.stale_ms >= NOW + tak::MIN_STALE_MS);
}

#[test]
fn sdk_geochat_maps_to_chat() {
    let p = v2::decode(&fixture("geochat_broadcast.bin")).unwrap();
    let Some(TakItem::Chat(m)) = tak::from_v2(&p, NOW) else {
        panic!("expected chat");
    };
    assert_eq!(m.sender_uid, "ANDROID-0000000000000003");
    assert_eq!(m.sender_callsign, "ETHEL");
    assert_eq!(m.message_id, "a1b2c3d4");
    assert_eq!(m.target, ChatTarget::All);
    assert_eq!(m.text, "at breach");

    let p = v2::decode(&fixture("geochat_dm.bin")).unwrap();
    let Some(TakItem::Chat(m)) = tak::from_v2(&p, NOW) else {
        panic!("expected chat");
    };
    assert_eq!(m.text, "cover by fire");
    assert_eq!(
        m.target,
        ChatTarget::Direct {
            uid: "ANDROID-0000000000000004".into(),
            callsign: "ANDROID-0000000000000004".into(),
        }
    );
}

#[test]
fn sdk_marker_maps_to_marker() {
    let p = v2::decode(&fixture("marker_spot.bin")).unwrap();
    let Some(TakItem::Unit {
        is_contact,
        cot_type,
        report,
        group,
        ..
    }) = tak::from_v2(&p, NOW)
    else {
        panic!("expected marker");
    };
    assert!(!is_contact);
    assert_eq!(group, None);
    assert_eq!(cot_type, "b-m-p-s-m");
    assert_eq!(report.callsign, "R 1");
}

// ------------------------------------------------------------ V2 往返

#[test]
fn v2_position_roundtrip_fits_and_compresses() {
    let wire = tak::position_to_v2(&position(), &me()).unwrap();
    assert!(wire.len() <= v2::MAX_WIRE_BYTES);
    assert_eq!(wire[0], v2::DICT_NON_AIRCRAFT, "PLI should compress");
    let p = v2::decode(&wire).unwrap();
    assert_eq!(p.tak_platform, "NexTAK");
    let Some(TakItem::Unit {
        report,
        is_contact,
        group,
        ..
    }) = tak::from_v2(&p, NOW)
    else {
        panic!()
    };
    assert!(is_contact);
    assert_eq!(group, Some(me().group));
    assert_eq!(report.uid, position().uid);
    assert!((report.lat - 25.0330).abs() < 1e-6);
    assert_eq!(report.hae_m, Some(12.0));
}

#[test]
fn v2_chat_roundtrip_all_and_direct() {
    for target in [
        ChatTarget::All,
        ChatTarget::Direct {
            uid: "ANDROID-0000000000000004".into(),
            callsign: "ANDROID-0000000000000004".into(),
        },
    ] {
        let m = chat(target);
        let wire = tak::chat_to_v2(&m, Some((25.0, 121.5)), &me()).unwrap();
        let p = v2::decode(&wire).unwrap();
        assert!(p.uid.starts_with("GeoChat.NEXTAK-0000000000000001."));
        let Some(TakItem::Chat(back)) = tak::from_v2(&p, NOW) else {
            panic!()
        };
        assert_eq!(back, m);
    }
}

#[test]
fn v2_rejects_bad_input() {
    assert!(v2::decode(&[]).is_err());
    assert!(v2::decode(&[0x00]).is_err());
    assert!(v2::decode(&[0x05, 1, 2, 3]).is_err());
    assert!(v2::decode(&[0x00, 1, 2, 3, 4, 5]).is_err());
    assert_eq!(
        v2::decode(&[v2::FLAG_FRAGMENT, 1, 2, 3, 4, 5, 6, 7]),
        Err(MeshError::Unsupported("V2 fragment"))
    );
    let long = ChatMessage {
        text: "x".repeat(tak::MAX_CHAT_BYTES + 1),
        ..chat(ChatTarget::All)
    };
    assert!(matches!(
        tak::chat_to_v2(&long, None, &me()),
        Err(MeshError::TooLarge(_))
    ));
}

#[test]
fn v2_uncompressed_flag_accepted() {
    let raw = TakPacketV2 {
        cot_type_id: tak::cot_type_id("a-f-G-U-C") as i32,
        uid: "TRACKER-1".into(),
        callsign: "TRK".into(),
        latitude_i: 250_000_000,
        longitude_i: 1_215_000_000,
        ..Default::default()
    };
    let mut wire = vec![v2::FLAG_UNCOMPRESSED];
    wire.extend(raw.encode_to_vec());
    assert_eq!(v2::decode(&wire).unwrap(), raw);
}

// ------------------------------------------------------------ V1

#[test]
fn v1_roundtrip_and_plugin_format() {
    let wire = tak::position_to_v1(&position(), &me());
    let p = TakPacket::decode(wire.as_slice()).unwrap();
    assert_eq!(p.contact.as_ref().unwrap().device_callsign, position().uid);
    let Some(TakItem::Unit { report, group, .. }) = tak::from_v1(&p, NOW, "x") else {
        panic!()
    };
    assert_eq!(report.callsign, "ALPHA");
    assert_eq!(group, Some(me().group));

    let m = chat(ChatTarget::All);
    let p = TakPacket::decode(tak::chat_to_v1(&m).unwrap().as_slice()).unwrap();
    // 聊天的寄件者欄位夾帶訊息 id，`to` 為公開聊天室名稱。
    assert_eq!(
        p.contact.as_ref().unwrap().device_callsign,
        format!("{}|{}", m.sender_uid, m.message_id)
    );
    let Some(proto::tak_packet::PayloadVariant::Chat(c)) = &p.payload_variant else {
        panic!()
    };
    assert_eq!(c.to.as_deref(), Some(tak::ALL_CHAT_ROOMS));
    assert_eq!(tak::from_v1(&p, NOW, "x"), Some(TakItem::Chat(m)));
}

#[test]
fn v1_receipts_and_missing_ids() {
    let p = TakPacket {
        contact: Some(proto::Contact {
            callsign: "BRAVO".into(),
            device_callsign: "ANDROID-2".into(),
        }),
        payload_variant: Some(proto::tak_packet::PayloadVariant::Chat(proto::GeoChat {
            message: "hello".into(),
            to: Some("All Chat Rooms".into()),
            ..Default::default()
        })),
        ..Default::default()
    };
    let Some(TakItem::Chat(m)) = tak::from_v1(&p, NOW, "fallback") else {
        panic!()
    };
    assert_eq!(m.message_id, "fallback");
    let mut ack = p.clone();
    if let Some(proto::tak_packet::PayloadVariant::Chat(c)) = &mut ack.payload_variant {
        c.message = "ACK:D:abc".into();
    }
    assert_eq!(tak::from_v1(&ack, NOW, "x"), None);
}

// ------------------------------------------------------------ 電台握手

fn from_radio(v: from_radio::PayloadVariant) -> Vec<u8> {
    FromRadio {
        id: 0,
        payload_variant: Some(v),
    }
    .encode_to_vec()
}

fn handshake(firmware: &str) -> MeshSession {
    let mut s = MeshSession::new(me(), 0x1234_5678);
    let start = ToRadio::decode(s.start_packet().as_slice()).unwrap();
    let Some(to_radio::PayloadVariant::WantConfigId(nonce)) = start.payload_variant else {
        panic!()
    };
    use from_radio::PayloadVariant as P;
    let msgs = [
        P::MyInfo(proto::MyNodeInfo {
            my_node_num: 0x0a0b_0c0d,
            ..Default::default()
        }),
        P::Metadata(proto::DeviceMetadata {
            firmware_version: firmware.into(),
            ..Default::default()
        }),
        P::NodeInfo(proto::NodeInfo {
            num: 0x0a0b_0c0d,
            user: Some(proto::User {
                long_name: "ALPHA".into(),
                short_name: "ALP".into(),
                ..Default::default()
            }),
            ..Default::default()
        }),
        P::NodeInfo(proto::NodeInfo {
            num: 0x1111_2222,
            user: Some(proto::User {
                long_name: "BRAVO".into(),
                role: config::device_config::Role::Tak as i32,
                ..Default::default()
            }),
            last_heard: 100,
            ..Default::default()
        }),
        P::Config(proto::Config {
            payload_variant: Some(config::PayloadVariant::Lora(config::LoRaConfig {
                region: config::lo_ra_config::RegionCode::Unset as i32,
                use_preset: true,
                hop_limit: 3,
                ..Default::default()
            })),
        }),
        P::Channel(proto::Channel {
            index: 0,
            role: proto::channel::Role::Primary as i32,
            settings: Some(ChannelSettings {
                psk: vec![1],
                ..Default::default()
            }),
        }),
    ];
    for m in msgs {
        s.handle_from_radio(&from_radio(m), NOW);
    }
    assert!(!s.is_ready());
    // 錯誤的 nonce 不算完成。
    assert!(s
        .handle_from_radio(&from_radio(P::ConfigCompleteId(nonce + 1)), NOW)
        .is_empty());
    let ev = s.handle_from_radio(&from_radio(P::ConfigCompleteId(nonce)), NOW);
    assert!(ev.contains(&MeshEvent::Ready));
    s
}

fn decode_packet(bytes: &[u8]) -> MeshPacket {
    let Some(to_radio::PayloadVariant::Packet(p)) = ToRadio::decode(bytes).unwrap().payload_variant
    else {
        panic!("not a packet")
    };
    p
}

fn data_of(p: &MeshPacket) -> &proto::Data {
    let Some(mesh_packet::PayloadVariant::Decoded(d)) = &p.payload_variant else {
        panic!()
    };
    d
}

#[test]
fn handshake_reports_radio_and_nodes() {
    let s = handshake("2.8.1.abcdef");
    let info = s.radio_info();
    assert!(info.ready);
    assert_eq!(info.node_num, 0x0a0b_0c0d);
    assert_eq!(info.long_name, "ALPHA");
    assert_eq!(info.region, "UNSET");
    assert_eq!(info.modem_preset, "LONG_FAST");
    assert!(info.public_key);
    assert_eq!(info.tak_version, 2);
    let nodes = s.nodes();
    assert_eq!(nodes.len(), 1, "own radio is not listed");
    assert_eq!(nodes[0].id, "!11112222");
    assert!(nodes[0].tak_role);
}

#[test]
fn not_ready_before_handshake() {
    let mut s = MeshSession::new(me(), 1);
    assert_eq!(s.position_packets(&position()), Err(MeshError::NotReady));
    assert_eq!(s.region_packets("TW"), Err(MeshError::NotReady));
    assert!(s.channel_url().is_none());
}

#[test]
fn firmware_selects_tak_version_and_v1_peers_add_copy() {
    let mut s = handshake("2.8.0.0");
    let out = s.position_packets(&position()).unwrap();
    assert_eq!(out.len(), 1);
    let p = decode_packet(&out[0]);
    assert_eq!(p.to, 0xFFFF_FFFF);
    assert_eq!(p.hop_limit, 3);
    assert_eq!(data_of(&p).portnum, PortNum::AtakPluginV2 as i32);

    // 收到 V1 封包後，位置與聊天另送一份 V1。
    let v1 = tak::position_to_v1(
        &PositionReport {
            uid: "ANDROID-9".into(),
            callsign: "CHARLIE".into(),
            ..position()
        },
        &me(),
    );
    let ev = s.handle_from_radio(&incoming(0x2222_3333, PortNum::AtakPlugin, v1), NOW);
    assert!(matches!(&ev[..], [MeshEvent::Tak(TakItem::Unit { .. })]));
    let out = s.chat_packets(&chat(ChatTarget::All), None).unwrap();
    let ports: Vec<i32> = out
        .iter()
        .map(|b| data_of(&decode_packet(b)).portnum)
        .collect();
    assert_eq!(
        ports,
        vec![PortNum::AtakPluginV2 as i32, PortNum::AtakPlugin as i32]
    );

    let mut old = handshake("2.7.15.abc");
    let out = old.position_packets(&position()).unwrap();
    assert_eq!(out.len(), 1);
    assert_eq!(
        data_of(&decode_packet(&out[0])).portnum,
        PortNum::AtakPlugin as i32
    );
}

fn incoming(from: u32, port: PortNum, payload: Vec<u8>) -> Vec<u8> {
    from_radio(from_radio::PayloadVariant::Packet(MeshPacket {
        from,
        to: 0xFFFF_FFFF,
        id: 42,
        payload_variant: Some(mesh_packet::PayloadVariant::Decoded(proto::Data {
            portnum: port as i32,
            payload,
            ..Default::default()
        })),
        ..Default::default()
    }))
}

#[test]
fn receives_v2_text_and_ignores_own_and_encrypted() {
    let mut s = handshake("2.8.1");
    let ev = s.handle_from_radio(
        &incoming(
            0x1111_2222,
            PortNum::AtakPluginV2,
            fixture("geochat_simple.bin"),
        ),
        NOW,
    );
    assert!(matches!(&ev[..], [MeshEvent::Tak(TakItem::Chat(_))]));

    let ev = s.handle_from_radio(
        &incoming(
            0x1111_2222,
            PortNum::TextMessageApp,
            "hi".as_bytes().to_vec(),
        ),
        NOW,
    );
    assert_eq!(
        ev,
        vec![MeshEvent::Text {
            from: 0x1111_2222,
            from_name: "BRAVO".into(),
            packet_id: 42,
            channel: 0,
            direct: false,
            text: "hi".into(),
        }]
    );

    // 自己電台的回送與無法解讀的封包。
    assert!(s
        .handle_from_radio(
            &incoming(0x0a0b_0c0d, PortNum::TextMessageApp, b"me".to_vec()),
            NOW
        )
        .is_empty());
    assert_eq!(
        s.handle_from_radio(
            &incoming(0x1111_2222, PortNum::AtakPluginV2, vec![0x00, 9, 9, 9]),
            NOW
        ),
        vec![MeshEvent::Undecodable]
    );
    let enc = from_radio(from_radio::PayloadVariant::Packet(MeshPacket {
        from: 0x1111_2222,
        payload_variant: Some(mesh_packet::PayloadVariant::Encrypted(vec![1, 2, 3])),
        ..Default::default()
    }));
    assert!(s.handle_from_radio(&enc, NOW).is_empty());
    assert!(s.handle_from_radio(b"\xff\xff\xff", NOW).is_empty());
}

fn admin_of(bytes: &[u8]) -> admin_message::PayloadVariant {
    let p = decode_packet(bytes);
    assert_eq!(p.to, 0x0a0b_0c0d, "admin goes to own radio");
    let d = data_of(&p);
    assert_eq!(d.portnum, PortNum::AdminApp as i32);
    AdminMessage::decode(d.payload.as_slice())
        .unwrap()
        .payload_variant
        .unwrap()
}

#[test]
fn join_replace_writes_channels_and_lora() {
    let mut s = handshake("2.8.1");
    let set = ChannelSet {
        settings: vec![
            ChannelSettings {
                name: "TEAM".into(),
                psk: vec![7; 32],
                ..Default::default()
            },
            ChannelSettings {
                name: "ADMIN".into(),
                psk: vec![8; 32],
                ..Default::default()
            },
        ],
        lora_config: Some(config::LoRaConfig {
            use_preset: true,
            modem_preset: config::lo_ra_config::ModemPreset::MediumFast as i32,
            region: config::lo_ra_config::RegionCode::Tw as i32,
            ..Default::default()
        }),
    };
    let url = channel_url::parse(&channel_url::generate(&set, false)).unwrap();
    let out = s.join_packets(&url, JoinMode::Replace).unwrap();
    // begin + 8 個頻道 + LoRa + commit
    assert_eq!(out.len(), 11);
    assert!(matches!(
        admin_of(&out[0]),
        admin_message::PayloadVariant::BeginEditSettings(true)
    ));
    let admin_message::PayloadVariant::SetChannel(c0) = admin_of(&out[1]) else {
        panic!()
    };
    assert_eq!(c0.role, proto::channel::Role::Primary as i32);
    assert_eq!(c0.settings.unwrap().name, "TEAM");
    let admin_message::PayloadVariant::SetChannel(c7) = admin_of(&out[8]) else {
        panic!()
    };
    assert_eq!(c7.role, proto::channel::Role::Disabled as i32);
    let admin_message::PayloadVariant::SetConfig(cfg) = admin_of(&out[9]) else {
        panic!()
    };
    let Some(config::PayloadVariant::Lora(l)) = cfg.payload_variant else {
        panic!()
    };
    assert!(l.tx_enabled);
    assert_eq!(l.hop_limit, 3, "keeps radio hop limit when URL has none");
    assert!(matches!(
        admin_of(&out[10]),
        admin_message::PayloadVariant::CommitEditSettings(true)
    ));

    let info = s.radio_info();
    assert_eq!(info.primary_channel, "TEAM");
    assert_eq!(info.region, "TW");
    assert_eq!(info.modem_preset, "MEDIUM_FAST");
    assert!(!info.public_key);
    // 產生的分享網址含兩個頻道與 LoRa 設定。
    let back = channel_url::parse(&s.channel_url().unwrap()).unwrap();
    assert_eq!(back.set.settings.len(), 2);
    assert_eq!(back.set.settings[1].name, "ADMIN");
}

#[test]
fn join_add_uses_free_slots_without_lora() {
    let mut s = handshake("2.8.1");
    let set = ChannelSet {
        settings: vec![ChannelSettings {
            name: "SIDE".into(),
            psk: vec![3; 16],
            ..Default::default()
        }],
        lora_config: Some(config::LoRaConfig::default()),
    };
    let url = channel_url::parse(&channel_url::generate(&set, true)).unwrap();
    assert!(url.add);
    let out = s.join_packets(&url, JoinMode::Add).unwrap();
    assert_eq!(out.len(), 3);
    let admin_message::PayloadVariant::SetChannel(c) = admin_of(&out[1]) else {
        panic!()
    };
    assert_eq!(c.index, 1);
    assert_eq!(c.role, proto::channel::Role::Secondary as i32);
    assert_eq!(s.radio_info().primary_channel, "", "primary unchanged");

    let many = ChannelSet {
        settings: vec![ChannelSettings::default(); 8],
        lora_config: None,
    };
    let url = channel_url::ChannelUrl {
        set: many,
        add: true,
    };
    assert_eq!(
        s.join_packets(&url, JoinMode::Add),
        Err(MeshError::NoFreeChannel)
    );
}

#[test]
fn region_and_owner() {
    let mut s = handshake("2.8.1");
    let out = s.region_packets("TW").unwrap();
    let admin_message::PayloadVariant::SetConfig(cfg) = admin_of(&out[0]) else {
        panic!()
    };
    let Some(config::PayloadVariant::Lora(l)) = cfg.payload_variant else {
        panic!()
    };
    assert_eq!(l.region, config::lo_ra_config::RegionCode::Tw as i32);
    assert_eq!(s.radio_info().region, "TW");
    assert!(s.region_packets("XX").is_err());
    assert!(nextak_mesh::session::region_codes().contains(&"TW".to_string()));

    let out = s.owner_packets("ALPHA-LONG-CALLSIGN", "ALPHA").unwrap();
    let admin_message::PayloadVariant::SetOwner(u) = admin_of(&out[0]) else {
        panic!()
    };
    assert_eq!(u.short_name, "ALPH");
    assert_eq!(s.radio_info().long_name, "ALPHA-LONG-CALLSIGN");
}

#[test]
fn device_role_and_tak_module() {
    let mut s = handshake("2.8.1");
    assert_eq!(s.radio_info().device_role, "");
    // 一般角色只送裝置設定。
    let out = s.role_packets("CLIENT_MUTE").unwrap();
    assert_eq!(out.len(), 1);
    assert_eq!(s.radio_info().device_role, "CLIENT_MUTE");
    // TAK 角色先送 TAK 模組（自己的隊伍與職務），最後送角色（電台會重開機）。
    let out = s.role_packets("TAK").unwrap();
    assert_eq!(out.len(), 2);
    let admin_message::PayloadVariant::SetModuleConfig(m) = admin_of(&out[0]) else {
        panic!()
    };
    let Some(proto::module_config::PayloadVariant::Tak(t)) = m.payload_variant else {
        panic!()
    };
    assert_eq!(t.team, proto::Team::Green as i32);
    assert_eq!(t.role, proto::MemberRole::TeamLead as i32);
    let admin_message::PayloadVariant::SetConfig(cfg) = admin_of(&out[1]) else {
        panic!()
    };
    let Some(config::PayloadVariant::Device(d)) = cfg.payload_variant else {
        panic!()
    };
    assert_eq!(d.role, config::device_config::Role::Tak as i32);
    assert!(s.role_packets("NOPE").is_err());
}

#[test]
fn v2_marker_roundtrip() {
    let m = nextak_model::MapMarker {
        uid: "NEXTAK-MARKER-1".into(),
        name: "OP1".into(),
        affiliation: nextak_model::MarkerAffiliation::Hostile,
        lat: 25.0331,
        lon: 121.5651,
        remarks: "2 vehicles 東側".into(),
        creator_uid: "NEXTAK-0000000000000001".into(),
        creator_callsign: "ALPHA".into(),
        timestamp_ms: NOW,
        stale_ms: NOW + 86_400_000,
    };
    let wire = tak::marker_to_v2(&m).unwrap();
    assert!(wire.len() <= v2::MAX_WIRE_BYTES);
    let p = v2::decode(&wire).unwrap();
    let Some(TakItem::Unit {
        report,
        is_contact,
        cot_type,
        group,
        remarks,
    }) = tak::from_v2(&p, NOW)
    else {
        panic!("expected marker")
    };
    assert!(!is_contact);
    assert_eq!(cot_type, "a-h-G");
    assert_eq!(group, None);
    assert_eq!(remarks.as_deref(), Some("2 vehicles 東側"));
    assert_eq!(report.uid, "NEXTAK-MARKER-1");
    assert_eq!(report.callsign, "OP1");
    assert!((report.lat - 25.0331).abs() < 1e-6);
}

#[test]
fn v2_exercise_roundtrip_fits_with_signature() {
    use nextak_model::exercise::{ExerciseAction, ExerciseEvent};
    // 最長的情況：裁判簽章（64 位元組 → 86 字元）＋倒地代碼。
    let e = ExerciseEvent {
        exercise_id: "a1b2c3d4".into(),
        action: ExerciseAction::Kia,
        target_uid: "NEXTAK-0123456789abcdef".into(),
        actor_uid: "NEXTAK-fedcba9876543210".into(),
        state: None,
        token: Some("0011223344556677".into()),
        at_s: 1_765_900_000,
        signature: Some(noisy(86, 3)),
        name: None,
        points: None,
        deadline_s: None,
    };
    let wire = tak::exercise_to_v2("NEXTAK-fedcba9876543210", &e).unwrap();
    assert!(wire.len() <= v2::MAX_WIRE_BYTES, "{} bytes", wire.len());
    let p = v2::decode(&wire).unwrap();
    assert_eq!(tak::from_v2(&p, NOW), Some(TakItem::Exercise(e)));
}

#[test]
fn v2_emergency_roundtrip() {
    use nextak_model::emergency::{EmergencyAlert, EmergencyKind};
    let a = EmergencyAlert {
        uid: "NEXTAK-0123456789abcdef-9-1-1".into(),
        author_uid: "NEXTAK-0123456789abcdef".into(),
        callsign: "ALPHA".into(),
        kind: EmergencyKind::Alert911,
        cancelled: false,
        lat: 25.0331,
        lon: 121.5651,
        timestamp_ms: NOW,
        stale_ms: NOW + 120_000,
    };
    let wire = tak::emergency_to_v2(&a).unwrap();
    let p = v2::decode(&wire).unwrap();
    let Some(TakItem::Emergency(b)) = tak::from_v2(&p, NOW) else {
        panic!("expected emergency")
    };
    assert_eq!(b.kind, EmergencyKind::Alert911);
    assert_eq!(b.uid, a.uid);
    assert_eq!(b.author_uid, a.author_uid);
    assert!(!b.cancelled);
    assert!((b.lat - a.lat).abs() < 1e-6);

    let c = EmergencyAlert {
        cancelled: true,
        ..a.clone()
    };
    let p = v2::decode(&tak::emergency_to_v2(&c).unwrap()).unwrap();
    let Some(TakItem::Emergency(d)) = tak::from_v2(&p, NOW) else {
        panic!("expected cancel")
    };
    assert!(d.cancelled);
    assert_eq!(d.uid, a.uid);
}

#[test]
fn v2_emergency_long_callsign_fits() {
    use nextak_model::emergency::{EmergencyAlert, EmergencyKind};
    for cancelled in [false, true] {
        let a = EmergencyAlert {
            uid: "NEXTAK-0123456789abcdef-9-1-1".into(),
            author_uid: "NEXTAK-0123456789abcdef".into(),
            callsign: "長".repeat(60),
            kind: EmergencyKind::InContact,
            cancelled,
            lat: 25.0331,
            lon: 121.5651,
            timestamp_ms: NOW,
            stale_ms: NOW + 120_000,
        };
        let wire = tak::emergency_to_v2(&a).expect("long callsign must still fit");
        let p = v2::decode(&wire).unwrap();
        let Some(TakItem::Emergency(b)) = tak::from_v2(&p, NOW) else {
            panic!("expected emergency")
        };
        assert_eq!(b.uid, a.uid);
        assert_eq!(b.cancelled, cancelled);
    }
}

/// 不易壓縮的 base64url 字串（模擬真實簽章與名稱）。
fn noisy(len: usize, seed: u64) -> String {
    const A: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    let mut x = seed;
    (0..len)
        .map(|_| {
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            A[(x % 64) as usize] as char
        })
        .collect()
}

#[test]
fn v2_exercise_claim_and_award_fit() {
    use nextak_model::exercise::{ExerciseAction, ExerciseEvent, MAX_NAME_B64};
    // 任務模式（ADR-028）：以真實長度、不易壓縮的值驗證放得進一個封包。
    let claim = ExerciseEvent {
        exercise_id: "a1b2c3d4".into(),
        action: ExerciseAction::Claim,
        target_uid: "o3fa9c1".into(),
        actor_uid: "NEXTAK-fedcba9876543210".into(),
        state: None,
        token: Some("9c1e44b07d2a6f13".into()),
        at_s: 1_765_900_000,
        signature: None,
        name: None,
        points: None,
        deadline_s: None,
    };
    let award = ExerciseEvent {
        action: ExerciseAction::Award,
        actor_uid: "r".into(),
        token: Some("NEXTAK-fedcba9876543210".into()),
        signature: Some(noisy(86, 7)),
        name: Some(noisy(MAX_NAME_B64, 11)),
        points: Some(999),
        deadline_s: None,
        ..claim.clone()
    };
    for e in [claim, award] {
        let wire = tak::exercise_to_v2("NEXTAK-0123456789abcdef", &e).unwrap();
        assert!(wire.len() <= v2::MAX_WIRE_BYTES, "{} bytes", wire.len());
        let p = v2::decode(&wire).unwrap();
        let Some(TakItem::Exercise(got)) = tak::from_v2(&p, NOW) else {
            panic!("expected exercise")
        };
        // 名稱放不下時截短（不在簽章內），其他欄位與簽章內容不變。
        assert_eq!(got.signing_payload(), e.signing_payload());
        assert_eq!(got.signature, e.signature);
        if let (Some(a), Some(b)) = (&got.name, &e.name) {
            assert!(b.starts_with(a.as_str()));
        }
    }
}
