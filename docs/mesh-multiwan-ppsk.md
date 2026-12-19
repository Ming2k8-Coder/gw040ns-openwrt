# Hướng dẫn Cấu hình Mesh, PPSK (Multi-VLAN), Multi-WAN & Offload (R6)

Bản firmware thành phẩm đã tích hợp sẵn toàn bộ các gói mạng nâng cao (`wpad-openssl`, `prplmesh 6.2.0`, `usteer`, `mwan3`, `bridger`, `luci-app-omci`, `gw040ns-wanport`).

---

## 1. Chuyển cổng LAN 1 (`lan1`) thành cổng WAN2 & Gộp tải Multi-WAN (`mwan3`)

Do GW040-NS không có cổng RJ45 WAN vật lý, dùng tiện ích tích hợp `/sbin/gw040ns-wanport` để tách `lan1` khỏi `br-lan` thành giao diện `wan2`:

```sh
gw040ns-wanport status     # Xem chế độ hiện tại (LAN hay WAN2)
gw040ns-wanport wan        # Tách lan1 khỏi br-lan -> tạo interface wan2 (DHCP, metric 20, zone wan)
gw040ns-wanport lan        # Trả lan1 về lại br-lan như mặc định
```

Sau khi kích hoạt `wan2`, vào **LuCI → Network → MultiWAN Manager (`mwan3`)** để cấu hình cân bằng tải / failover giữa đường quang chính (`wan` PPPoE) và đường quang phụ (`wan2` trên `lan1`).

---

## 2. 1 SSID Chung Phân tách VLAN theo Mật khẩu (PPSK / Dynamic VLAN)

Nhờ tích hợp **`wpad-openssl`** (`hostapd v2.12` + `libssl.so.3`), bạn có thể phát cùng 1 tên Wi-Fi nhưng tự động đưa thiết bị vào VLAN tương ứng theo mật khẩu nhập vào:

```sh
# 1. Tạo bảng mật khẩu -> VLAN ID
cat << 'EOF' > /etc/hostapd.wpa_psk
10 00:00:00:00:00:00 MatKhauMangHome
20 00:00:00:00:00:00 MatKhauMangKhach
EOF
chmod 600 /etc/hostapd.wpa_psk

# 2. Kích hoạt Dynamic VLAN + 802.11r trên radio mong muốn (ví dụ default_radio0 / default_radio1)
uci set wireless.default_radio0.ssid='Ten_WiFi_Chung'
uci set wireless.default_radio0.encryption='psk2'
uci set wireless.default_radio0.dynamic_vlan='1'
uci set wireless.default_radio0.wpa_psk_file='/etc/hostapd.wpa_psk'
uci set wireless.default_radio0.ieee80211r='1'
uci commit wireless
wifi reload
```

> Khuyến nghị cho băng tần **5 GHz (MT7916)**: khóa cố định kênh không thuộc DFS (`36`, `40`, `44`, `48` hoặc `149`, băng thông `HE80`) để tránh rớt gói khi radar DFS quét.

---

## 3. EasyMesh (`prplMesh 6.2.0`) & Chuyển vùng (`usteer`)

- **EasyMesh (`prplMesh 6.2.0`)**: Có sẵn cả `beerocks_controller` (Controller) và `beerocks_agent` (Agent) tại `/usr/libexec/prplmesh/bin/` cùng cấu hình `/etc/config/prplmesh` để ghép Mesh với các node hỗ trợ EasyMesh/prplMesh (ví dụ các router OpenWrt chạy prplMesh).
  ```sh
  uci set prplmesh.config.enable='1'
  uci set prplmesh.config.management_mode='Multi-AP-Controller-and-Agent'
  uci commit prplmesh
  /etc/init.d/prplmesh enable && /etc/init.d/prplmesh start
  ```
- **Roaming hỗ trợ 802.11k/v (`usteer`)**: Quản lý trực tiếp tại **LuCI → Network → Usteer** (chọn dùng `usteer` hoặc `prplmesh`, tránh bật đồng thời cả hai quản lý cùng 1 radio).

---

## 4. Tăng tốc Chuyển mạch & Hardware Offload (`bridger` + PPE)

- **`bridger`**: Tự động tăng tốc luồng L2 giữa Wi-Fi và Ethernet bằng BPF fast-path:
  ```sh
  /etc/init.d/bridger enable && /etc/init.d/bridger start
  ```
- **EN7523 PPE Hardware Offload (`airoha_eth.en7523_offload`)**:
  - Mặc định bật `BIT(0)` (IPv4 TCP offload).
  - Kiểm tra giá trị hiện tại: `cat /sys/module/airoha_eth/parameters/en7523_offload`.
  - Bật Software/Hardware Flow Offloading trong **LuCI → Network → Firewall → Routing/NAT Offloading**.
