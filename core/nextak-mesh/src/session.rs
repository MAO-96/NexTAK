//! 與一台 Meshtastic 電台的連線狀態機。不做 I/O：App 把電台送來的 `FromRadio` 位元組交給
//! [`MeshSession::handle_from_radio`]，要送給電台的 `ToRadio` 位元組由各個 `*_packets` 方法產生，
//! 再由 App 的 BLE（或之後的 USB、TCP）層寫入電台。

use std::collections::{BTreeMap, HashMap};

use prost::Message;

use crate::channel_url::{self, ChannelUrl};
use crate::error::MeshError;
use crate::proto::{
    admin_message, channel::Role as ChannelRole, config, config::lo_ra_config::ModemPreset,
    config::lo_ra_config::RegionCode, from_radio, mesh_packet, to_radio, AdminMessage, Channel,
    ChannelSet, ChannelSettings, Config, Data, FromRadio, Heartbeat, MeshPacket, ModuleConfig,
    NodeInfo, PortNum, TakPacket, ToRadio, User,
};
use crate::tak::{self, SelfInfo, TakItem};
use crate::v2;
use nextak_model::{ChatMessage, MapMarker, PositionReport, SharedRoute};

/// 廣播位址。
pub const BROADCAST: u32 = 0xFFFF_FFFF;
/// 電台最多 8 個頻道。
pub const MAX_CHANNELS: usize = 8;
/// 預設跳數（電台設定未知時）。
const DEFAULT_HOP_LIMIT: u32 = 3;

/// 電台目前狀態（給 UI 顯示）。
#[derive(Debug, Clone, PartialEq, Default)]
pub struct RadioInfo {
    pub node_num: u32,
    pub long_name: String,
    pub short_name: String,
    pub firmware: String,
    /// LoRa 區域代碼，例如 `TW`；`UNSET` 表示尚未設定（電台不會發射）。
    pub region: String,
    /// 調變預設值，例如 `LONG_FAST`；不使用預設值時為空字串。
    pub modem_preset: String,
    pub primary_channel: String,
    /// 主頻道金鑰等同公開。
    pub public_key: bool,
    /// 送出 TAK 資料用的版本（1 或 2）。
    pub tak_version: u8,
    /// 電台角色，例如 `CLIENT`、`TAK`；尚未收到設定時為空字串。
    pub device_role: String,
    /// 握手完成。
    pub ready: bool,
}

/// 網路上的一個 Mesh 節點。
#[derive(Debug, Clone, PartialEq)]
pub struct MeshNode {
    pub num: u32,
    /// `!` 加 8 位十六進位，例如 `!a1b2c3d4`。
    pub id: String,
    pub long_name: String,
    pub short_name: String,
    /// 最後聽到時間，Unix 秒；未知為 0。
    pub last_heard: u32,
    pub snr: f32,
    pub hops_away: Option<u32>,
    pub battery: Option<u32>,
    pub lat: Option<f64>,
    pub lon: Option<f64>,
    /// 電台角色為 TAK 或 TAK_TRACKER。
    pub tak_role: bool,
}

/// 電台送來的事件。
#[derive(Debug, Clone, PartialEq)]
pub enum MeshEvent {
    /// 電台資訊或設定有變（呼叫 [`MeshSession::radio_info`] 取得最新狀態）。
    RadioChanged,
    /// 握手完成，可以送資料。
    Ready,
    /// 電台重新開機（App 應重新握手）。
    Rebooted,
    Node(MeshNode),
    /// TAK 位置、標記或聊天。
    Tak(TakItem),
    /// 一般 Meshtastic 文字（埠 1）。
    Text {
        from: u32,
        from_name: String,
        packet_id: u32,
        channel: u32,
        /// 私訊給自己的電台。
        direct: bool,
        text: String,
    },
    /// 收到無法解讀的 TAK 封包。
    Undecodable,
}

/// 加入頻道的方式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum JoinMode {
    /// 電台頻道與 LoRa 設定改成和網址一樣。
    Replace,
    /// 保留現有頻道，加入為次要頻道（不改 LoRa 設定）。
    Add,
}

/// 一台電台的連線狀態。
#[derive(Debug)]
pub struct MeshSession {
    nonce: u32,
    next_id: u32,
    me: SelfInfo,
    my_node: Option<u32>,
    firmware: Option<String>,
    lora: Option<config::LoRaConfig>,
    device: Option<config::DeviceConfig>,
    channels: BTreeMap<i32, Channel>,
    nodes: HashMap<u32, NodeInfo>,
    ready: bool,
    peer_v1_seen: bool,
    /// TAK 資料使用的頻道索引。
    pub tak_channel: u32,
}

fn node_id(num: u32) -> String {
    format!("!{num:08x}")
}

fn to_radio(v: to_radio::PayloadVariant) -> Vec<u8> {
    ToRadio {
        payload_variant: Some(v),
    }
    .encode_to_vec()
}

/// 韌體版本字串（例如 `2.8.1.abc123`）是否為 2.8 以上。
fn supports_v2(firmware: &str) -> bool {
    let mut it = firmware.split('.').map(|s| s.parse::<u32>().unwrap_or(0));
    let major = it.next().unwrap_or(0);
    let minor = it.next().unwrap_or(0);
    (major, minor) >= (2, 8)
}

impl MeshSession {
    /// `seed` 用來產生握手 nonce 與封包 id（App 傳入亂數）。
    pub fn new(me: SelfInfo, seed: u32) -> Self {
        Self {
            nonce: seed | 1,
            next_id: seed.rotate_left(16) | 1,
            me,
            my_node: None,
            firmware: None,
            lora: None,
            device: None,
            channels: BTreeMap::new(),
            nodes: HashMap::new(),
            ready: false,
            peer_v1_seen: false,
            tak_channel: 0,
        }
    }

    /// 更新自己的身分（呼號變更、電量）。
    pub fn set_self(&mut self, me: SelfInfo) {
        self.me = me;
    }

    /// 握手：要求電台送出設定與節點資料庫。連線後先送這個，再一直讀 FromRadio 到空為止。
    pub fn start_packet(&mut self) -> Vec<u8> {
        self.ready = false;
        to_radio(to_radio::PayloadVariant::WantConfigId(self.nonce))
    }

    /// 保持連線的心跳（建議每 5 分鐘一次）。
    pub fn heartbeat_packet(&mut self) -> Vec<u8> {
        let nonce = self.take_id();
        to_radio(to_radio::PayloadVariant::Heartbeat(Heartbeat { nonce }))
    }

    /// 告知電台即將斷線。
    pub fn disconnect_packet(&self) -> Vec<u8> {
        to_radio(to_radio::PayloadVariant::Disconnect(true))
    }

    /// 自己的 uid。
    pub fn self_uid(&self) -> &str {
        &self.me.uid
    }

    pub fn is_ready(&self) -> bool {
        self.ready
    }

    fn take_id(&mut self) -> u32 {
        // 簡單的線性同餘，避免連續封包 id 重複；0 保留給電台自行指定。
        self.next_id = self
            .next_id
            .wrapping_mul(1_664_525)
            .wrapping_add(1_013_904_223);
        if self.next_id == 0 {
            self.next_id = 1;
        }
        self.next_id
    }

    fn hop_limit(&self) -> u32 {
        self.lora
            .as_ref()
            .map(|l| l.hop_limit)
            .filter(|h| *h > 0)
            .unwrap_or(DEFAULT_HOP_LIMIT)
    }

    fn data_packet(&mut self, port: PortNum, payload: Vec<u8>, to: u32, channel: u32) -> Vec<u8> {
        let id = self.take_id();
        let hop_limit = self.hop_limit();
        to_radio(to_radio::PayloadVariant::Packet(MeshPacket {
            to,
            channel,
            id,
            hop_limit,
            want_ack: to != BROADCAST,
            payload_variant: Some(mesh_packet::PayloadVariant::Decoded(Data {
                portnum: port as i32,
                payload,
                ..Default::default()
            })),
            ..Default::default()
        }))
    }

    fn admin_packet(&mut self, msg: admin_message::PayloadVariant) -> Result<Vec<u8>, MeshError> {
        let me = self.my_node.ok_or(MeshError::NotReady)?;
        let payload = AdminMessage {
            payload_variant: Some(msg),
            ..Default::default()
        }
        .encode_to_vec();
        Ok(self.data_packet(PortNum::AdminApp, payload, me, 0))
    }

    /// 送出 TAK 資料用的版本。
    pub fn tak_version(&self) -> u8 {
        match &self.firmware {
            Some(f) if !supports_v2(f) => 1,
            _ => 2,
        }
    }

    // ------------------------------------------------------------ 接收

    /// 處理電台送來的一個 FromRadio。
    pub fn handle_from_radio(&mut self, bytes: &[u8], now_ms: i64) -> Vec<MeshEvent> {
        let Ok(msg) = FromRadio::decode(bytes) else {
            return vec![];
        };
        use from_radio::PayloadVariant as P;
        match msg.payload_variant {
            Some(P::MyInfo(i)) => {
                self.my_node = Some(i.my_node_num);
                vec![MeshEvent::RadioChanged]
            }
            Some(P::Metadata(m)) => {
                self.firmware = Some(m.firmware_version);
                vec![MeshEvent::RadioChanged]
            }
            Some(P::Config(c)) => match c.payload_variant {
                Some(config::PayloadVariant::Lora(l)) => {
                    self.lora = Some(l);
                    vec![MeshEvent::RadioChanged]
                }
                Some(config::PayloadVariant::Device(d)) => {
                    self.device = Some(d);
                    vec![MeshEvent::RadioChanged]
                }
                _ => vec![],
            },
            Some(P::Channel(ch)) => {
                self.channels.insert(ch.index, ch);
                vec![MeshEvent::RadioChanged]
            }
            Some(P::NodeInfo(n)) => {
                let num = n.num;
                self.nodes.insert(num, n);
                let mut ev = vec![MeshEvent::Node(self.node(num).expect("just inserted"))];
                if Some(num) == self.my_node {
                    ev.push(MeshEvent::RadioChanged);
                }
                ev
            }
            Some(P::ConfigCompleteId(id)) if id == self.nonce => {
                self.ready = true;
                vec![MeshEvent::RadioChanged, MeshEvent::Ready]
            }
            Some(P::Rebooted(_)) => {
                self.ready = false;
                vec![MeshEvent::Rebooted]
            }
            Some(P::Packet(p)) => self.handle_packet(p, now_ms),
            _ => vec![],
        }
    }

    fn handle_packet(&mut self, p: MeshPacket, now_ms: i64) -> Vec<MeshEvent> {
        let Some(mesh_packet::PayloadVariant::Decoded(data)) = p.payload_variant else {
            // 無法解密（不同頻道金鑰）的封包。
            return vec![];
        };
        if Some(p.from) == self.my_node {
            return vec![];
        }
        let port = PortNum::try_from(data.portnum).unwrap_or(PortNum::UnknownApp);
        match port {
            PortNum::AtakPluginV2 => match v2::decode(&data.payload) {
                Ok(pkt) => tak::from_v2(&pkt, now_ms)
                    .map(MeshEvent::Tak)
                    .into_iter()
                    .collect(),
                Err(_) => vec![MeshEvent::Undecodable],
            },
            PortNum::AtakPlugin => match TakPacket::decode(data.payload.as_slice()) {
                Ok(pkt) if !pkt.is_compressed => {
                    self.peer_v1_seen = true;
                    let fallback = format!("{}-{:08x}", node_id(p.from), p.id);
                    tak::from_v1(&pkt, now_ms, &fallback)
                        .map(MeshEvent::Tak)
                        .into_iter()
                        .collect()
                }
                _ => vec![MeshEvent::Undecodable],
            },
            PortNum::TextMessageApp => match String::from_utf8(data.payload) {
                Ok(text) if !text.trim().is_empty() => vec![MeshEvent::Text {
                    from: p.from,
                    from_name: self.node_name(p.from),
                    packet_id: p.id,
                    channel: p.channel,
                    direct: p.to != BROADCAST,
                    text,
                }],
                _ => vec![],
            },
            PortNum::NodeinfoApp => {
                if let Ok(user) = User::decode(data.payload.as_slice()) {
                    let n = self.nodes.entry(p.from).or_insert_with(|| NodeInfo {
                        num: p.from,
                        ..Default::default()
                    });
                    n.user = Some(user);
                    n.last_heard = (now_ms / 1000) as u32;
                    n.snr = p.rx_snr;
                    return vec![MeshEvent::Node(self.node(p.from).expect("inserted"))];
                }
                vec![]
            }
            PortNum::PositionApp => {
                if let Ok(pos) = crate::proto::Position::decode(data.payload.as_slice()) {
                    let n = self.nodes.entry(p.from).or_insert_with(|| NodeInfo {
                        num: p.from,
                        ..Default::default()
                    });
                    n.position = Some(pos);
                    n.last_heard = (now_ms / 1000) as u32;
                    n.snr = p.rx_snr;
                    return vec![MeshEvent::Node(self.node(p.from).expect("inserted"))];
                }
                vec![]
            }
            _ => vec![],
        }
    }

    fn node_name(&self, num: u32) -> String {
        self.nodes
            .get(&num)
            .and_then(|n| n.user.as_ref())
            .map(|u| u.long_name.clone())
            .filter(|s| !s.is_empty())
            .unwrap_or_else(|| node_id(num))
    }

    /// 取得節點資訊。
    pub fn node(&self, num: u32) -> Option<MeshNode> {
        let n = self.nodes.get(&num)?;
        let user = n.user.clone().unwrap_or_default();
        let pos = n.position.as_ref();
        let tak_role = matches!(
            config::device_config::Role::try_from(user.role),
            Ok(config::device_config::Role::Tak | config::device_config::Role::TakTracker)
        );
        Some(MeshNode {
            num,
            id: node_id(num),
            long_name: user.long_name,
            short_name: user.short_name,
            last_heard: n.last_heard,
            snr: n.snr,
            hops_away: n.hops_away,
            battery: n.device_metrics.and_then(|m| m.battery_level),
            lat: pos
                .and_then(|p| p.latitude_i)
                .filter(|v| *v != 0)
                .map(|v| f64::from(v) / 1e7),
            lon: pos
                .and_then(|p| p.longitude_i)
                .filter(|v| *v != 0)
                .map(|v| f64::from(v) / 1e7),
            tak_role,
        })
    }

    /// 所有已知節點（不含自己的電台）。
    pub fn nodes(&self) -> Vec<MeshNode> {
        let mut v: Vec<_> = self
            .nodes
            .keys()
            .filter(|n| Some(**n) != self.my_node)
            .filter_map(|n| self.node(*n))
            .collect();
        v.sort_by_key(|n| std::cmp::Reverse(n.last_heard));
        v
    }

    /// 電台目前狀態。
    pub fn radio_info(&self) -> RadioInfo {
        let me = self.my_node.and_then(|n| self.nodes.get(&n));
        let user = me.and_then(|n| n.user.clone()).unwrap_or_default();
        let primary = self
            .channels
            .values()
            .find(|c| c.role == ChannelRole::Primary as i32)
            .and_then(|c| c.settings.clone())
            .unwrap_or_default();
        let lora = self.lora.clone().unwrap_or_default();
        RadioInfo {
            node_num: self.my_node.unwrap_or(0),
            long_name: user.long_name,
            short_name: user.short_name,
            firmware: self.firmware.clone().unwrap_or_default(),
            region: RegionCode::try_from(lora.region)
                .map(|r| r.as_str_name().to_string())
                .unwrap_or_default(),
            modem_preset: if lora.use_preset {
                ModemPreset::try_from(lora.modem_preset)
                    .map(|p| p.as_str_name().to_string())
                    .unwrap_or_default()
            } else {
                String::new()
            },
            primary_channel: primary.name.clone(),
            public_key: channel_url::is_public_key(&primary.psk),
            tak_version: self.tak_version(),
            device_role: self
                .device
                .as_ref()
                .and_then(|d| config::device_config::Role::try_from(d.role).ok())
                .map(|r| r.as_str_name().to_string())
                .unwrap_or_default(),
            ready: self.ready,
        }
    }

    // ------------------------------------------------------------ 送出 TAK

    /// 自己的位置 → 要寫入電台的封包。電台 2.8 以上送 V2；網路上有 V1 使用者時另送一份 V1。
    pub fn position_packets(&mut self, p: &PositionReport) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        let mut out = Vec::new();
        let ch = self.tak_channel;
        if self.tak_version() == 2 {
            let wire = tak::position_to_v2(p, &self.me)?;
            out.push(self.data_packet(PortNum::AtakPluginV2, wire, BROADCAST, ch));
        }
        if self.tak_version() == 1 || self.peer_v1_seen {
            let wire = tak::position_to_v1(p, &self.me);
            out.push(self.data_packet(PortNum::AtakPlugin, wire, BROADCAST, ch));
        }
        Ok(out)
    }

    /// 聊天 → 要寫入電台的封包（規則同 [`Self::position_packets`]）。
    pub fn chat_packets(
        &mut self,
        m: &ChatMessage,
        pos: Option<(f64, f64)>,
    ) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        let mut out = Vec::new();
        let ch = self.tak_channel;
        if self.tak_version() == 2 {
            let wire = tak::chat_to_v2(m, pos, &self.me)?;
            out.push(self.data_packet(PortNum::AtakPluginV2, wire, BROADCAST, ch));
        }
        if self.tak_version() == 1 || self.peer_v1_seen {
            let wire = tak::chat_to_v1(m)?;
            out.push(self.data_packet(PortNum::AtakPlugin, wire, BROADCAST, ch));
        }
        Ok(out)
    }

    /// 對收到的私訊回送達／已讀回條 → 要寫入電台的封包（只有 V2；V1 網路回傳空清單）。
    pub fn receipt_packets(
        &mut self,
        original: &ChatMessage,
        kind: nextak_model::ReceiptKind,
    ) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        if self.tak_version() != 2 {
            return Ok(Vec::new());
        }
        let ch = self.tak_channel;
        let wire = tak::receipt_to_v2(original, kind, &self.me)?;
        Ok(vec![self.data_packet(
            PortNum::AtakPluginV2,
            wire,
            BROADCAST,
            ch,
        )])
    }

    /// 分享路線 → 要寫入電台的封包。只有 V2（電台 2.8 以上）能送路線；V1 網路回傳空清單。
    pub fn route_packets(&mut self, r: &SharedRoute) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        if self.tak_version() != 2 {
            return Ok(Vec::new());
        }
        let ch = self.tak_channel;
        let wire = tak::route_to_v2(r)?;
        Ok(vec![self.data_packet(
            PortNum::AtakPluginV2,
            wire,
            BROADCAST,
            ch,
        )])
    }

    /// 自己放的標記 → 要寫入電台的封包（只有 V2；V1 網路沒有標記格式，回傳空清單）。
    pub fn marker_packets(&mut self, m: &MapMarker) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        if self.tak_version() != 2 {
            return Ok(Vec::new());
        }
        let ch = self.tak_channel;
        let wire = tak::marker_to_v2(m)?;
        Ok(vec![self.data_packet(
            PortNum::AtakPluginV2,
            wire,
            BROADCAST,
            ch,
        )])
    }

    /// 自己畫的圖形 → 要寫入電台的封包（只有 V2；V1 回傳空清單）。
    pub fn shape_packets(
        &mut self,
        x: &nextak_model::shape::MapShape,
    ) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        if self.tak_version() != 2 {
            return Ok(Vec::new());
        }
        let ch = self.tak_channel;
        let wire = tak::shape_to_v2(x)?;
        Ok(vec![self.data_packet(
            PortNum::AtakPluginV2,
            wire,
            BROADCAST,
            ch,
        )])
    }

    /// 緊急警報或取消 → 要寫入電台的封包（只有 V2；V1 回傳空清單）。
    pub fn emergency_packets(
        &mut self,
        a: &nextak_model::emergency::EmergencyAlert,
    ) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        if self.tak_version() != 2 {
            return Ok(Vec::new());
        }
        let ch = self.tak_channel;
        let wire = tak::emergency_to_v2(a)?;
        let p = self.data_packet(PortNum::AtakPluginV2, wire, BROADCAST, ch);
        Ok(vec![p])
    }

    /// 演練事件 → 要寫入電台的封包（只有 V2；V1 網路回傳空清單）。
    pub fn exercise_packets(
        &mut self,
        e: &nextak_model::exercise::ExerciseEvent,
    ) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        if self.tak_version() != 2 {
            return Ok(Vec::new());
        }
        let ch = self.tak_channel;
        let wire = tak::exercise_to_v2(&self.me.uid, e)?;
        Ok(vec![self.data_packet(
            PortNum::AtakPluginV2,
            wire,
            BROADCAST,
            ch,
        )])
    }

    /// 刪除路線或標記 → 要寫入電台的封包（只有 V2）。
    pub fn delete_packets(
        &mut self,
        target_uid: &str,
        target_type: &str,
    ) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        if self.tak_version() != 2 {
            return Ok(Vec::new());
        }
        let ch = self.tak_channel;
        let uid = self.me.uid.clone();
        let wire = tak::delete_to_v2(&uid, target_uid, target_type)?;
        Ok(vec![self.data_packet(
            PortNum::AtakPluginV2,
            wire,
            BROADCAST,
            ch,
        )])
    }

    // ------------------------------------------------------------ 電台設定

    /// 目前頻道的分享網址（給 Meshtastic App 使用者掃描）。握手完成前為 None。
    pub fn channel_url(&self) -> Option<String> {
        if !self.ready {
            return None;
        }
        let settings: Vec<ChannelSettings> = self
            .channels
            .values()
            .filter(|c| c.role != ChannelRole::Disabled as i32)
            .filter_map(|c| c.settings.clone())
            .collect();
        if settings.is_empty() {
            return None;
        }
        Some(channel_url::generate(
            &ChannelSet {
                settings,
                lora_config: self.lora.clone(),
            },
            false,
        ))
    }

    /// 依頻道網址設定電台，回傳要寫入的封包。電台套用 LoRa 設定後可能重新開機，App 需重新連線。
    pub fn join_packets(
        &mut self,
        url: &ChannelUrl,
        mode: JoinMode,
    ) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        let set = &url.set;
        let mut channels = Vec::new();
        match mode {
            JoinMode::Replace => {
                for i in 0..MAX_CHANNELS {
                    let (role, settings) = match set.settings.get(i) {
                        Some(s) if i == 0 => (ChannelRole::Primary, s.clone()),
                        Some(s) => (ChannelRole::Secondary, s.clone()),
                        None => (ChannelRole::Disabled, ChannelSettings::default()),
                    };
                    channels.push(Channel {
                        index: i as i32,
                        settings: Some(settings),
                        role: role as i32,
                    });
                }
            }
            JoinMode::Add => {
                let free: Vec<i32> = (1..MAX_CHANNELS as i32)
                    .filter(|i| {
                        self.channels
                            .get(i)
                            .is_none_or(|c| c.role == ChannelRole::Disabled as i32)
                    })
                    .collect();
                if free.len() < set.settings.len() {
                    return Err(MeshError::NoFreeChannel);
                }
                for (s, i) in set.settings.iter().zip(free) {
                    channels.push(Channel {
                        index: i,
                        settings: Some(s.clone()),
                        role: ChannelRole::Secondary as i32,
                    });
                }
            }
        }
        let lora = match (mode, &set.lora_config) {
            (JoinMode::Replace, Some(l)) => Some(self.merge_lora(l.clone())),
            _ => None,
        };

        let mut out =
            vec![self.admin_packet(admin_message::PayloadVariant::BeginEditSettings(true))?];
        for ch in &channels {
            out.push(self.admin_packet(admin_message::PayloadVariant::SetChannel(ch.clone()))?);
        }
        if let Some(l) = &lora {
            out.push(
                self.admin_packet(admin_message::PayloadVariant::SetConfig(Config {
                    payload_variant: Some(config::PayloadVariant::Lora(l.clone())),
                }))?,
            );
        }
        out.push(self.admin_packet(admin_message::PayloadVariant::CommitEditSettings(true))?);

        for ch in channels {
            self.channels.insert(ch.index, ch);
        }
        if let Some(l) = lora {
            self.lora = Some(l);
        }
        Ok(out)
    }

    /// 網址的 LoRa 設定沒有區域時保留電台目前的區域；一律允許發射。
    fn merge_lora(&self, mut l: config::LoRaConfig) -> config::LoRaConfig {
        if l.region == RegionCode::Unset as i32 {
            if let Some(cur) = &self.lora {
                l.region = cur.region;
            }
        }
        l.tx_enabled = true;
        if l.hop_limit == 0 {
            l.hop_limit = self.hop_limit();
        }
        l
    }

    /// 設定 LoRa 區域（例如 `TW`）。
    pub fn region_packets(&mut self, region: &str) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        let code = RegionCode::from_str_name(region).ok_or(MeshError::Unsupported("region"))?;
        let mut l = self.lora.clone().unwrap_or(config::LoRaConfig {
            use_preset: true,
            hop_limit: DEFAULT_HOP_LIMIT,
            ..Default::default()
        });
        l.region = code as i32;
        l.tx_enabled = true;
        let p = self.admin_packet(admin_message::PayloadVariant::SetConfig(Config {
            payload_variant: Some(config::PayloadVariant::Lora(l.clone())),
        }))?;
        self.lora = Some(l);
        Ok(vec![p])
    }

    /// 設定電台角色（例如 `CLIENT`、`TAK`、`TAK_TRACKER`）。角色為 `TAK` 或 `TAK_TRACKER` 時，
    /// 同時把電台 TAK 模組的隊伍顏色與職務設成自己的設定。電台收到後會重新開機。
    pub fn role_packets(&mut self, role: &str) -> Result<Vec<Vec<u8>>, MeshError> {
        use config::device_config::Role;
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        let r = Role::from_str_name(role).ok_or(MeshError::Unsupported("role"))?;
        let mut d = self.device.clone().unwrap_or_default();
        d.role = r as i32;
        let mut out = Vec::new();
        if matches!(r, Role::Tak | Role::TakTracker) {
            out.push(
                self.admin_packet(admin_message::PayloadVariant::SetModuleConfig(
                    ModuleConfig {
                        payload_variant: Some(crate::proto::module_config::PayloadVariant::Tak(
                            crate::proto::module_config::TakConfig {
                                team: self.me.group.team.mesh_code(),
                                role: self.me.group.role.mesh_code(),
                            },
                        )),
                    },
                ))?,
            );
        }
        // 角色最後送：電台套用角色後會重新開機。
        out.push(
            self.admin_packet(admin_message::PayloadVariant::SetConfig(Config {
                payload_variant: Some(config::PayloadVariant::Device(d.clone())),
            }))?,
        );
        self.device = Some(d);
        Ok(out)
    }

    /// 把電台名稱設成呼號（長名稱）與 4 字元短名稱。
    pub fn owner_packets(
        &mut self,
        long_name: &str,
        short_name: &str,
    ) -> Result<Vec<Vec<u8>>, MeshError> {
        if !self.ready {
            return Err(MeshError::NotReady);
        }
        let long: String = long_name.trim().chars().take(39).collect();
        let short: String = short_name.trim().chars().take(4).collect();
        if long.is_empty() {
            return Err(MeshError::Unsupported("empty name"));
        }
        let user = User {
            long_name: long.clone(),
            short_name: short.clone(),
            ..Default::default()
        };
        let p = self.admin_packet(admin_message::PayloadVariant::SetOwner(user))?;
        if let Some(n) = self.my_node.and_then(|n| self.nodes.get_mut(&n)) {
            let u = n.user.get_or_insert_with(Default::default);
            u.long_name = long;
            u.short_name = short;
        }
        Ok(vec![p])
    }
}

/// 韌體支援的所有 LoRa 區域代碼（不依國家限制，COMMS.md 法規原則）。
pub fn region_codes() -> Vec<String> {
    (0..=64)
        .filter_map(|i| RegionCode::try_from(i).ok())
        .filter(|r| *r != RegionCode::Unset)
        .map(|r| r.as_str_name().to_string())
        .collect()
}
