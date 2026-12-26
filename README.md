# Dual Wi-Fi Acceleration (Direct Dual-STA) v2.3

> **Created by Zico Risky Alfiansyah**  
> True Dual Wi-Fi (`wlan0` 2.4 GHz + `wlan1` 5 GHz simultaneously) for rooted Android devices — compact OLED Bento UI, Bilingual (**Bahasa Indonesia & English**), Per-App **Game → Wi-Fi 2** + **Download → Dual 2×** simultaneous routing, Global 50/50 Load Balancing, Anti-Putus Failover, Live Speedtest, About & Changelog modal, and Quick Settings Tile.

---

## Screenshots

| Compact Bento Dashboard (ID) | About & Credits | English Mode & Changelog |
| :---: | :---: | :---: |
| ![Dashboard](docs/screenshots/dashboard-live.png) | ![About](docs/screenshots/about-credits.png) | ![Changelog](docs/screenshots/changelog-en.png) |

---

## Fitur Utama / Key Features

- **Compact Modern UI + Bilingual (ID / EN):** Desain OLED Bento ringkas yang muat 1 layar, tombol ganti bahasa instan **Bahasa Indonesia ↔ English**, dan menu **About & Changelog** tersendiri.
- **True Dual-STA (`wlan0` + `wlan1` Bersamaan):** Mengendalikan `wlan1` langsung via `wpa_supplicant` + `wpactrl.dex` + `busybox udhcpc`, tetap bekerja penuh meski HAL vendor melaporkan `mIsDbs: false` (seperti MediaTek Dimensity / MT6895 di Custom ROM AOSP).
- **Per-App Dual Wi-Fi Profiles (Game & Download Aktif Bersamaan!):**
  - **Game → Wi-Fi 2 (`wlan1` Dedicated):** Pilih game apa saja agar routed eksklusif ke Wi-Fi 2 (5 GHz, ping & jitter super rendah) via `ip rule pref 10500 uidrange`.
  - **Download → Dual 2× (`wlan0` + `wlan1` 50/50):** Pilih aplikasi download/browser (Play Store, Chrome, ES File Explorer, Telegram, YouTube, IDM/1DM, dll.) agar otomatis membagi koneksi 50/50 ke kedua Wi-Fi sekaligus via `iptables -t mangle -m owner --uid-owner` + `CONNMARK`.
- **3 Mode Percepatan Kernel-Level:**
  1. **Smart Dual:** Game → Wi-Fi 2 (`wlan1`) + Download Apps → Dual 2× (`wlan0+wlan1`) + Anti-Putus Failover.
  2. **Speed 2×:** Global 50/50 `CONNMARK` + `xt_statistic` Load Balance untuk semua aplikasi (jalan di kernel tanpa `CONFIG_IP_ROUTE_MULTIPATH`).
  3. **Failover (Anti-Putus):** Fallback otomatis `pref 31500 lookup 1066` tepat di bawah `wlan0`.
- **Built-in Smart Ping & Live Speedtest:** Ping ICMP dengan auto-fallback TCP RTT + Speedtest download Cloudflare (Wi-Fi 1, Wi-Fi 2, Dual 2× paralel) + monitor throughput `↓/↑` real-time.
- **Quick Settings Tile, Auto-Reconnect Watchdog & Auto-Boot (`service.sh`):** Lengkap dengan deteksi otomatis BusyBox untuk **Magisk, KernelSU, SukiSU, BakaSU, dan APatch**.

---

## Changelog

### v2.3
- Compact & modern OLED Bento UI redesign
- Instant Bilingual switcher (**Bahasa Indonesia / English**)
- Simultaneous Per-App Dual Routing: **Game → Wi-Fi 2** + **Download → Dual 2×** with separate App Pickers
- Dedicated **About & Changelog** modal with credits to **Zico Risky Alfiansyah**

### v2.2
- Built-in Cloudflare Live Speedtest (Wi-Fi 1, Wi-Fi 2, Combined 2×)
- Smart Ping (ICMP + automatic TCP RTT fallback)
- Live RX/TX rate monitor, Quick Settings Tile, Auto-Reconnect Watchdog & Auto-Boot
- Universal BusyBox auto-detection + Flashable Root Module ZIP

### v2.1
- Per-connection 50/50 `CONNMARK` + `xt_statistic` Load Balance (no `CONFIG_IP_ROUTE_MULTIPATH` required)
- Anti-Drop Failover (`pref 31500`), exact kernel subnet route in `table 1066`, single background `udhcpc -b`

### v2.0
- Direct `wlan1` STA engine via `wpa_supplicant` + `wpactrl.dex` + `NAT MASQUERADE` bypassing `mIsDbs: false`

---

## Cara Install / Installation

1. Download **`DualWiFi-Acceleration-v2.3-Module.zip`** dari [`dist/`](dist/) atau **GitHub Releases**.
2. Flash lewat **KernelSU / SukiSU / BakaSU / Magisk / APatch Manager**, lalu reboot.
3. Buka aplikasi **Dual Wi-Fi**, izinkan akses **Root**, tekan **Scan Wi-Fi ke-2**, pilih jaringan beda band (2.4 GHz + 5 GHz), dan tekan **Simpan & Konek**.

### Build dari Source / Build from Source
```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

---

## Credits & License

- **Creator & Maintainer:** **Zico Risky Alfiansyah**
- **License:** [MIT License](LICENSE)
