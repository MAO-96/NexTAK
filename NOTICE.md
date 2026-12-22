# NOTICE

NexTAK
Copyright (C) 2026 NexTAK 著作權人（公司或個人主體確定後更新）

本程式為自由軟體：您可以依自由軟體基金會發布的 GNU 通用公共授權條款（GNU General Public License）
第 3 版，或（依您的選擇）任何更新的版本，重新散布及／或修改本程式。

本程式散布的目的是希望它有用，但**不提供任何擔保**；甚至不包含可售性或特定用途適用性的默示擔保。
詳情請見 GNU 通用公共授權條款。授權全文見 [LICENSE](LICENSE)。

SPDX-License-Identifier: GPL-3.0-or-later

例外：`services/nextak-room-server/` 採 AGPL-3.0-or-later，全文見該目錄的 `LICENSE`。

## 第三方元件

本專案使用或包含的第三方元件依其各自授權條款散布。下表是授權要求的唯一標示清單；元件被 NexTAK 自有實作取代後即移除。

| 元件 | 版本 | 授權 | 用途 |
|---|---|---|---|
| Cargokit（`apps/nextak/rust_builder/cargokit/`） | 隨 flutter_rust_bridge 2.13.0 | MIT | 原生建置時編譯 Rust |
| Meshtastic protobufs（`third_party/meshtastic-protobufs/`） | commit `c8508268`（2026-12-12） | GPL-3.0 | Meshtastic 電台協定與 TAK 封包型別 |
| Meshtastic TAKPacket-SDK V2 字典（`third_party/takpacket-sdk/dictionaries/`）與測試資料（`tests/fixtures/mesh/takpacket-sdk/`） | 0.11.3（`8e6e2932`） | GPL-3.0 | TAK 封包 V2 壓縮；一致性測試 |

## 地形高程資料

通視分析（ROADMAP 1.24）從 Terrain Tiles on AWS 下載高程圖磚，資料來源標示：

- United States 3DEP (formerly NED) and global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey.
- Global ETOPO1 terrain data U.S. National Oceanic and Atmospheric Administration.
- Europe terrain data produced using Copernicus data and information funded by the European Union - EU-DEM layers.
- ArcticDEM terrain data DEM(s) were created from DigitalGlobe, Inc., imagery and funded under National Science Foundation awards 1043681, 1559691, and 1542736.
- Australia terrain data © Commonwealth of Australia (Geoscience Australia) 2017.
- Austria terrain data © offene Daten Österreichs – Digitales Geländemodell (DGM) Österreich.
- Canada terrain data contains information licensed under the Open Government Licence – Canada.
- Mexico terrain data source: INEGI, Continental relief, 2016.
- New Zealand terrain data Copyright 2011 Crown copyright (c) Land Information New Zealand and the New Zealand Government (All rights reserved).
- Norway terrain data © Kartverket.
- United Kingdom terrain data © Environment Agency copyright and/or database right 2015. All rights reserved.

透過套件管理器取得的相依套件（Rust crate、Dart／Flutter 套件）依其各自授權，App 內授權頁會列出全部授權全文。

## 商標

「NexTAK」名稱與標誌不在 GPL 授權範圍內。GPL 允許任何人修改與散布本程式，但衍生版本不得以 NexTAK 名稱或標誌發布，
以免使用者誤認為官方版本。

「TAK」、「ATAK」、「iTAK」、「WinTAK」為其各自權利人之名稱。NexTAK 不是官方 TAK 產品，僅描述為「TAK 相容」。
「Meshtastic」為 Meshtastic LLC 之商標。
