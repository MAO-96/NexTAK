//! TAK 封包 V2（埠 78）的線上格式：1 位元組旗標＋以 zstd 字典壓縮（去掉 4 位元組 magic）的
//! `TAKPacketV2` protobuf；旗標 `0xFF` 表示未壓縮。字典 ID `0x00` 一般、`0x01` 航空器。

use std::io::Read;

use prost::Message;

use crate::error::MeshError;
use crate::proto::TakPacketV2;

/// 未壓縮旗標。
pub const FLAG_UNCOMPRESSED: u8 = 0xFF;
/// 分段封包旗標（本版不重組，直接略過）。
pub const FLAG_FRAGMENT: u8 = 0xFE;
/// 補送請求旗標（協定保留，略過）。
pub const FLAG_REPAIR: u8 = 0xFD;
/// 一般字典 ID。
pub const DICT_NON_AIRCRAFT: u8 = 0x00;
/// 航空器字典 ID。
pub const DICT_AIRCRAFT: u8 = 0x01;
/// 單一封包的線上長度上限（位元組）。
pub const MAX_WIRE_BYTES: usize = 225;
/// 解壓後的長度上限（位元組）。
pub const MAX_DECOMPRESSED: usize = 4096;

const ZSTD_MAGIC: [u8; 4] = [0x28, 0xB5, 0x2F, 0xFD];

static DICT_NON_AIRCRAFT_BYTES: &[u8] =
    include_bytes!("../../../third_party/takpacket-sdk/dictionaries/dict_non_aircraft.zstd");
static DICT_AIRCRAFT_BYTES: &[u8] =
    include_bytes!("../../../third_party/takpacket-sdk/dictionaries/dict_aircraft.zstd");

fn dictionary(id: u8) -> Option<&'static [u8]> {
    match id {
        DICT_NON_AIRCRAFT => Some(DICT_NON_AIRCRAFT_BYTES),
        DICT_AIRCRAFT => Some(DICT_AIRCRAFT_BYTES),
        _ => None,
    }
}

/// 依 CoT 類型選字典：第三段為 `A`（航空器）用航空器字典，其餘用一般字典。
pub fn dictionary_for(cot_type: &str) -> u8 {
    if cot_type.split('-').nth(2) == Some("A") {
        DICT_AIRCRAFT
    } else {
        DICT_NON_AIRCRAFT
    }
}

/// 解碼一個埠 78 的封包。分段（`0xFE`）與補送請求（`0xFD`）回傳 [`MeshError::Unsupported`]。
pub fn decode(wire: &[u8]) -> Result<TakPacketV2, MeshError> {
    if wire.len() < 2 {
        return Err(MeshError::Malformed("V2 payload too short"));
    }
    let flags = wire[0];
    let body = &wire[1..];
    let raw = match flags {
        FLAG_UNCOMPRESSED => body.to_vec(),
        FLAG_FRAGMENT | FLAG_REPAIR => return Err(MeshError::Unsupported("V2 fragment")),
        f => {
            let dict =
                dictionary(f & 0x3F).ok_or(MeshError::Unsupported("V2 unknown dictionary"))?;
            decompress(body, dict)?
        }
    };
    if raw.len() > MAX_DECOMPRESSED {
        return Err(MeshError::Malformed("V2 payload too large"));
    }
    TakPacketV2::decode(raw.as_slice()).map_err(|_| MeshError::Malformed("V2 protobuf"))
}

fn decompress(body: &[u8], dict: &[u8]) -> Result<Vec<u8>, MeshError> {
    let mut framed = Vec::with_capacity(body.len() + 4);
    framed.extend_from_slice(&ZSTD_MAGIC);
    framed.extend_from_slice(body);
    let mut dec = zstd::stream::read::Decoder::with_dictionary(framed.as_slice(), dict)
        .map_err(|_| MeshError::Malformed("V2 zstd"))?;
    // 多讀 1 位元組以偵測超過上限的內容。
    let mut out = Vec::new();
    (&mut dec)
        .take(MAX_DECOMPRESSED as u64 + 1)
        .read_to_end(&mut out)
        .map_err(|_| MeshError::Malformed("V2 zstd"))?;
    Ok(out)
}

/// 編碼成埠 78 的封包：壓縮後不比原始小時改送未壓縮（`0xFF`）。超過 [`MAX_WIRE_BYTES`] 時回傳錯誤。
pub fn encode(packet: &TakPacketV2, cot_type: &str) -> Result<Vec<u8>, MeshError> {
    let raw = packet.encode_to_vec();
    let id = dictionary_for(cot_type);
    let compressed = compress(&raw, dictionary(id).expect("built-in dictionary"))?;
    let wire = if raw.len() <= compressed.len() {
        let mut w = Vec::with_capacity(raw.len() + 1);
        w.push(FLAG_UNCOMPRESSED);
        w.extend_from_slice(&raw);
        w
    } else {
        let mut w = Vec::with_capacity(compressed.len() + 1);
        w.push(id);
        w.extend_from_slice(&compressed);
        w
    };
    if wire.len() > MAX_WIRE_BYTES {
        return Err(MeshError::TooLarge(wire.len()));
    }
    Ok(wire)
}

fn compress(raw: &[u8], dict: &[u8]) -> Result<Vec<u8>, MeshError> {
    let mut c = zstd::bulk::Compressor::with_dictionary(19, dict)
        .map_err(|_| MeshError::Malformed("zstd init"))?;
    use zstd::zstd_safe::CParameter;
    for p in [
        CParameter::ContentSizeFlag(false),
        CParameter::ChecksumFlag(false),
        CParameter::DictIdFlag(false),
    ] {
        c.set_parameter(p)
            .map_err(|_| MeshError::Malformed("zstd param"))?;
    }
    let out = c
        .compress(raw)
        .map_err(|_| MeshError::Malformed("zstd compress"))?;
    match out.strip_prefix(&ZSTD_MAGIC) {
        Some(body) => Ok(body.to_vec()),
        None => Err(MeshError::Malformed("zstd magic")),
    }
}
