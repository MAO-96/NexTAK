# adapters/

通訊媒介的 Transport Adapter。每種媒介一個獨立適配器，只負責送出與收到位元組及回報連線狀態；CoT 編解碼在 core/ 上層處理。

預計：`tcp-tls`、`udp-multicast`、`meshtastic`（P0 優先）、`meshcore`（後續）、`usb-serial`。
