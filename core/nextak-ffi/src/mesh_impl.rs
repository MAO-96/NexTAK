//! [`crate::api::mesh`] 的實作。iOS 建置不含 `nextak-mesh`（第三方 GPL 元件），改用回傳錯誤的替代版本。

#[cfg(not(target_os = "ios"))]
pub use real::*;
#[cfg(target_os = "ios")]
pub use stub::*;

#[cfg(not(target_os = "ios"))]
mod real {
    use std::sync::{Mutex, MutexGuard};

    use nextak_mesh::proto::config::lo_ra_config::{ModemPreset, RegionCode};
    use nextak_mesh::{
        channel_url, JoinMode, MeshError, MeshEvent, MeshNode, MeshSession, RadioInfo, SelfInfo,
        TakItem,
    };
    use nextak_model::{ChatMessage, ChatTarget};

    use crate::api::core::{group_names, group_of, MapMarkerDto, PositionDto};
    use crate::api::emergency::EmergencyAlertDto;
    use crate::api::exercise::ExerciseEventDto;
    use crate::api::mesh::*;
    use crate::api::route::SharedRouteDto;
    use crate::api::shape::MapShapeDto;
    use crate::api::tak::ChatDto;

    pub const SUPPORTED: bool = true;

    static SESSION: Mutex<Option<MeshSession>> = Mutex::new(None);

    fn lock() -> MutexGuard<'static, Option<MeshSession>> {
        SESSION.lock().unwrap_or_else(|e| e.into_inner())
    }

    fn err(e: MeshError) -> anyhow::Error {
        anyhow::anyhow!("{}: {}", e.code(), e)
    }

    fn with<T>(f: impl FnOnce(&mut MeshSession) -> Result<T, MeshError>) -> anyhow::Result<T> {
        match lock().as_mut() {
            Some(s) => f(s).map_err(err),
            None => Err(err(MeshError::NotReady)),
        }
    }

    fn self_info(me: MeshSelfDto) -> SelfInfo {
        SelfInfo {
            uid: me.uid,
            callsign: me.callsign,
            battery: me.battery,
            app_version: me.app_version,
            group: group_of(&me.team, &me.role),
        }
    }

    pub fn open(me: MeshSelfDto, seed: u32) -> anyhow::Result<Vec<u8>> {
        let mut s = MeshSession::new(self_info(me), seed);
        let p = s.start_packet();
        *lock() = Some(s);
        Ok(p)
    }

    pub fn restart() -> anyhow::Result<Vec<u8>> {
        with(|s| Ok(s.start_packet()))
    }

    pub fn close() -> Option<Vec<u8>> {
        lock().take().map(|s| s.disconnect_packet())
    }

    pub fn set_self(me: MeshSelfDto) {
        if let Some(s) = lock().as_mut() {
            s.set_self(self_info(me));
        }
    }

    fn node_dto(n: MeshNode) -> MeshNodeDto {
        MeshNodeDto {
            num: n.num,
            id: n.id,
            long_name: n.long_name,
            short_name: n.short_name,
            last_heard: n.last_heard,
            snr: n.snr,
            hops_away: n.hops_away,
            battery: n.battery,
            lat: n.lat,
            lon: n.lon,
            tak_role: n.tak_role,
        }
    }

    fn event(kind: MeshEventKind) -> MeshEventDto {
        MeshEventDto {
            kind,
            node: None,
            position: None,
            is_contact: false,
            cot_type: None,
            team: None,
            role: None,
            remarks: None,
            message: None,
            native_text: false,
            route: None,
            uid: None,
            exercise: None,
            emergency: None,
            shape: None,
            receipt_from: None,
        }
    }

    fn event_dto(e: MeshEvent, self_uid: &str) -> MeshEventDto {
        use MeshEventKind as K;
        match e {
            MeshEvent::RadioChanged => event(K::RadioChanged),
            MeshEvent::Ready => event(K::Ready),
            MeshEvent::Rebooted => event(K::Rebooted),
            MeshEvent::Undecodable => event(K::Undecodable),
            MeshEvent::Node(n) => MeshEventDto {
                node: Some(node_dto(n)),
                ..event(K::Node)
            },
            MeshEvent::Tak(TakItem::Unit {
                report,
                is_contact,
                cot_type,
                group,
                remarks,
            }) => {
                let (team, role) = group_names(group);
                MeshEventDto {
                    position: Some(report.into()),
                    is_contact,
                    cot_type: Some(cot_type),
                    team,
                    role,
                    remarks,
                    ..event(K::Unit)
                }
            }
            MeshEvent::Tak(TakItem::Chat(m)) => MeshEventDto {
                message: Some(m.into()),
                ..event(K::Chat)
            },
            MeshEvent::Tak(TakItem::ChatReceipt(r)) => MeshEventDto {
                uid: Some(r.message_id),
                cot_type: Some(r.kind.cot_type().into()),
                receipt_from: r.from,
                ..event(K::ChatReceipt)
            },
            MeshEvent::Tak(TakItem::Route(r)) => MeshEventDto {
                route: Some(r.into()),
                ..event(K::Route)
            },
            MeshEvent::Tak(TakItem::Removed(uid)) => MeshEventDto {
                uid: Some(uid),
                ..event(K::Removed)
            },
            MeshEvent::Tak(TakItem::Exercise(e)) => MeshEventDto {
                exercise: Some(e.into()),
                ..event(K::Exercise)
            },
            MeshEvent::Tak(TakItem::Emergency(a)) => MeshEventDto {
                emergency: Some(a.into()),
                ..event(K::Emergency)
            },
            MeshEvent::Tak(TakItem::Shape(x)) => MeshEventDto {
                shape: Some(x.into()),
                ..event(K::Shape)
            },
            MeshEvent::Text {
                from,
                from_name,
                packet_id,
                direct,
                text,
                ..
            } => {
                let sender_uid = format!("!{from:08x}");
                let target = if direct {
                    ChatTarget::Direct {
                        uid: self_uid.to_string(),
                        callsign: self_uid.to_string(),
                    }
                } else {
                    ChatTarget::All
                };
                let m = ChatMessage {
                    message_id: format!("mesh-{from:08x}-{packet_id:08x}"),
                    sender_uid,
                    sender_callsign: from_name,
                    target,
                    text,
                    timestamp_ms: 0,
                    ext: None,
                };
                MeshEventDto {
                    message: Some(m.into()),
                    native_text: true,
                    ..event(K::Chat)
                }
            }
        }
    }

    pub fn handle(bytes: Vec<u8>, now_ms: i64) -> Vec<MeshEventDto> {
        let mut g = lock();
        let Some(s) = g.as_mut() else {
            return vec![];
        };
        let self_uid = s.self_uid().to_string();
        s.handle_from_radio(&bytes, now_ms)
            .into_iter()
            .map(|e| {
                let mut d = event_dto(e, &self_uid);
                if let Some(m) = d.message.as_mut() {
                    if m.timestamp_ms == 0 {
                        m.timestamp_ms = now_ms;
                    }
                }
                d
            })
            .collect()
    }

    fn radio_dto(r: RadioInfo) -> MeshRadioDto {
        MeshRadioDto {
            node_num: r.node_num,
            long_name: r.long_name,
            short_name: r.short_name,
            firmware: r.firmware,
            region: r.region,
            modem_preset: r.modem_preset,
            primary_channel: r.primary_channel,
            public_key: r.public_key,
            tak_version: r.tak_version,
            device_role: r.device_role,
            ready: r.ready,
        }
    }

    pub fn radio() -> Option<MeshRadioDto> {
        lock().as_ref().map(|s| radio_dto(s.radio_info()))
    }

    pub fn nodes() -> Vec<MeshNodeDto> {
        lock()
            .as_ref()
            .map(|s| s.nodes().into_iter().map(node_dto).collect())
            .unwrap_or_default()
    }

    pub fn heartbeat() -> Option<Vec<u8>> {
        lock().as_mut().map(|s| s.heartbeat_packet())
    }

    pub fn position_packets(p: PositionDto) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.position_packets(&p.into()))
    }

    pub fn chat_packets(m: ChatDto, pos: Option<(f64, f64)>) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.chat_packets(&m.into(), pos))
    }

    pub fn receipt_packets(m: ChatDto, read: bool) -> anyhow::Result<Vec<Vec<u8>>> {
        let kind = if read {
            nextak_model::ReceiptKind::Read
        } else {
            nextak_model::ReceiptKind::Delivered
        };
        with(|s| s.receipt_packets(&m.into(), kind))
    }

    pub fn route_packets(r: SharedRouteDto) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.route_packets(&r.into()))
    }

    pub fn delete_route_packets(uid: String) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.delete_packets(&uid, "b-m-r"))
    }

    pub fn marker_packets(m: MapMarkerDto) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.marker_packets(&m.into()))
    }

    pub fn shape_packets(x: MapShapeDto) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.shape_packets(&x.into()))
    }

    pub fn exercise_packets(e: ExerciseEventDto) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.exercise_packets(&e.into()))
    }

    pub fn emergency_packets(a: EmergencyAlertDto) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.emergency_packets(&a.into()))
    }

    pub fn delete_packets(uid: String, cot_type: String) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.delete_packets(&uid, &cot_type))
    }

    pub fn parse_channel_url(url: String) -> anyhow::Result<MeshChannelUrlDto> {
        let u = channel_url::parse(&url).map_err(err)?;
        let lora = u.set.lora_config.as_ref();
        Ok(MeshChannelUrlDto {
            channels: u
                .set
                .settings
                .iter()
                .map(|c| MeshChannelDto {
                    name: c.name.clone(),
                    public_key: channel_url::is_public_key(&c.psk),
                })
                .collect(),
            region: lora
                .and_then(|l| RegionCode::try_from(l.region).ok())
                .filter(|r| *r != RegionCode::Unset)
                .map(|r| r.as_str_name().to_string()),
            modem_preset: lora
                .filter(|l| l.use_preset)
                .and_then(|l| ModemPreset::try_from(l.modem_preset).ok())
                .map(|p| p.as_str_name().to_string()),
            add: u.add,
        })
    }

    pub fn join_packets(url: String, add: bool) -> anyhow::Result<Vec<Vec<u8>>> {
        let u = channel_url::parse(&url).map_err(err)?;
        let mode = if add {
            JoinMode::Add
        } else {
            JoinMode::Replace
        };
        with(|s| s.join_packets(&u, mode))
    }

    pub fn region_packets(region: String) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.region_packets(&region))
    }

    pub fn role_packets(role: String) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.role_packets(&role))
    }

    pub fn owner_packets(long_name: String, short_name: String) -> anyhow::Result<Vec<Vec<u8>>> {
        with(|s| s.owner_packets(&long_name, &short_name))
    }

    pub fn channel_url() -> Option<String> {
        lock().as_ref().and_then(|s| s.channel_url())
    }

    pub fn regions() -> Vec<String> {
        nextak_mesh::session::region_codes()
    }
}

#[cfg(target_os = "ios")]
mod stub {
    use crate::api::core::{MapMarkerDto, PositionDto};
    use crate::api::emergency::EmergencyAlertDto;
    use crate::api::exercise::ExerciseEventDto;
    use crate::api::mesh::*;
    use crate::api::route::SharedRouteDto;
    use crate::api::shape::MapShapeDto;
    use crate::api::tak::ChatDto;

    pub const SUPPORTED: bool = false;

    fn unsupported<T>() -> anyhow::Result<T> {
        Err(anyhow::anyhow!(
            "MESH_UNSUPPORTED_PLATFORM: Meshtastic is not included in this build"
        ))
    }

    pub fn open(_: MeshSelfDto, _: u32) -> anyhow::Result<Vec<u8>> {
        unsupported()
    }
    pub fn restart() -> anyhow::Result<Vec<u8>> {
        unsupported()
    }
    pub fn close() -> Option<Vec<u8>> {
        None
    }
    pub fn set_self(_: MeshSelfDto) {}
    pub fn handle(_: Vec<u8>, _: i64) -> Vec<MeshEventDto> {
        vec![]
    }
    pub fn radio() -> Option<MeshRadioDto> {
        None
    }
    pub fn nodes() -> Vec<MeshNodeDto> {
        vec![]
    }
    pub fn heartbeat() -> Option<Vec<u8>> {
        None
    }
    pub fn position_packets(_: PositionDto) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn chat_packets(_: ChatDto, _: Option<(f64, f64)>) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn receipt_packets(_: ChatDto, _: bool) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn route_packets(_: SharedRouteDto) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn delete_route_packets(_: String) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn marker_packets(_: MapMarkerDto) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn shape_packets(_: MapShapeDto) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn exercise_packets(_: ExerciseEventDto) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn emergency_packets(_: EmergencyAlertDto) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn delete_packets(_: String, _: String) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn parse_channel_url(_: String) -> anyhow::Result<MeshChannelUrlDto> {
        unsupported()
    }
    pub fn join_packets(_: String, _: bool) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn region_packets(_: String) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn role_packets(_: String) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn owner_packets(_: String, _: String) -> anyhow::Result<Vec<Vec<u8>>> {
        unsupported()
    }
    pub fn channel_url() -> Option<String> {
        None
    }
    pub fn regions() -> Vec<String> {
        vec![]
    }
}
