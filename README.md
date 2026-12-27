# Dual Wi-Fi Acceleration (Direct Dual-STA) v2.4.1

[![Release](https://img.shields.io/badge/Version-v2.4.1-0a84ff?style=for-the-badge)](https://github.com/zickalf/Dual-WiFi-Acceleration/releases)
[![License](https://img.shields.io/badge/License-MIT-30d158?style=for-the-badge)](LICENSE)
[![Android](https://img.shields.io/badge/Android-12--17%20Root-bf5af2?style=for-the-badge)](#persyaratan--requirements)
[![WhatsApp Feedback](https://img.shields.io/badge/Feedback-WhatsApp%200822--2360--1100-25D366?style=for-the-badge&logo=whatsapp&logoColor=white)](https://wa.me/6282223601100?text=Halo%20Zico%2C%20feedback%20Dual%20Wi-Fi%20Acceleration%20v2.4%3A%20)

> **Created by [Zico Risky Alfiansyah](https://github.com/zickalf)**  
> True Dual Wi-Fi (**`wlan0` 2.4 GHz + `wlan1` 5 GHz simultaneously**) for rooted Android devices — compact OLED Bento UI, Bilingual (**Bahasa Indonesia & English**), **Anti-Drop Gaming Mode**, **Per-App Download Dual 2×**, Global 50/50 Load Balancing, Multi-Stream Cloudflare Speedtest with Same-ISP Detector, Quick Settings Tile, and Direct WhatsApp Feedback.

---

## Screenshots

| Compact Bento Dashboard | About, Credits & Feedback | Live Dual 2× Speedtest (EN) |
| :---: | :---: | :---: |
| ![Dashboard](docs/screenshots/dashboard-live.png) | ![About](docs/screenshots/about-credits.png) | ![Speedtest](docs/screenshots/changelog-en.png) |

---

## Fitur Utama / Key Features

- **Compact OLED Bento UI + Bilingual (`ID` / `EN`):** Muat 1 layar tanpa scroll, tombol ganti bahasa instan **Bahasa Indonesia ↔ English**, serta modal **About & Changelog** lengkap.
- **True Dual-STA (`wlan0` + `wlan1` Bersamaan):** Mengendalikan `wlan1` langsung melalui `wpa_supplicant` + `wpactrl.dex` + `busybox udhcpc`, tetap aktif meski HAL vendor melaporkan `mIsDbs: false` (seperti MediaTek Dimensity / MT6895 pada Custom ROM AOSP).
- **Gaming Dual Wi-Fi (Ping Rendah + Anti-Putus):**
  - Game pilihan diarahkan ke **Wi-Fi 2 (5 GHz)** untuk ping & jitter rendah (`ip rule pref 10500 uidrange`).
  - Dilengkapi **Anti-Putus Watchdog (10 detik)** & **Kernel Failover (`pref 31500`)**: bila Wi-Fi 2 drop/putus, game otomatis dialihkan kembali ke `wlan0` tanpa disconnect sambil `wlan1` menyambung ulang otomatis!
- **Per-App Download → Dual 2× (`wlan0` + `wlan1` Aktif Bersamaan):**
  - Pilih aplikasi download/browser (Play Store, Chrome, ES File Explorer, Telegram, YouTube, 1DM/ADM, dll.) untuk membagi koneksi **50/50 ke Wi-Fi 1 + Wi-Fi 2 secara paralel** via `iptables -t mangle -m owner --uid-owner` + `CONNMARK`.
- **3 Mode Percepatan Kernel-Level:**
  1. **Smart Dual:** Game → Wi-Fi 2 (Anti-Putus) + Download Apps → Dual 2× + Failover.
  2. **Speed 2×:** Global 50/50 `CONNMARK` + `xt_statistic` Load Balance untuk semua aplikasi (jalan di kernel tanpa `CONFIG_IP_ROUTE_MULTIPATH`).
  3. **Failover (Anti-Putus):** Fallback otomatis `pref 31500 lookup 1066` tepat di bawah `wlan0`.
- **Multi-Stream Live Speedtest + Deteksi 1 ISP vs 2 ISP:**
  - Mengukur kecepatan **Wi-Fi 1**, **Wi-Fi 2**, dan **Dual 2× (4 stream paralel: 2× `wlan0` + 2× `wlan1`)** via Cloudflare CDN.
  - **Catatan Teknis Speed 2×:**
    - Jika Wi-Fi 1 & Wi-Fi 2 berasal dari **2 ISP berbeda** (mis. Wi-Fi rumah + Hotspot 4G/5G HP lain), kecepatan download paralel **terjumlah penuh (`Wi-Fi 1 + Wi-Fi 2`)**.
    - Jika Wi-Fi 1 & Wi-Fi 2 berasal dari **1 router / 1 ISP yang sama** (IP publik identik), total kecepatan dibatasi oleh bandwidth maksimal ISP tersebut — namun Dual Wi-Fi tetap menghilangkan bottleneck 2.4 GHz, menjaga ping game tetap stabil di 5 GHz, dan memberikan proteksi anti-putus.
- **Quick Settings Tile, Auto-Boot (`service.sh`), & Universal Root:** Mendukung **Magisk, KernelSU, SukiSU, BakaSU, dan APatch**.

---

## Persyaratan / Requirements

1. Android 12 – 17 Rooted (**Magisk / KernelSU / SukiSU / BakaSU / APatch**).
2. Perangkat dengan chip Wi-Fi Dual-STA / DBS (`wlan0` + `wlan1`), teruji penuh di **Xiaomi 12T (`plato` / MT6895)** Android 17.
3. 2 jaringan Wi-Fi **beda band (`2.4 GHz` + `5 GHz`)**.

---

## Cara Install / Installation

1. Download **`DualWiFi-Acceleration-v2.4.1-Module.zip`** dari halaman [**GitHub Releases**](https://github.com/zickalf/Dual-WiFi-Acceleration/releases) atau folder [`dist/`](dist/).
2. Flash melalui **KernelSU / SukiSU / BakaSU / Magisk / APatch Manager**, lalu **Reboot**.
3. Buka aplikasi **Dual Wi-Fi**, izinkan akses **Root**, tekan **Scan Wi-Fi ke-2**, pilih jaringan beda band, masukkan password, lalu tekan **Simpan & Konek**.
4. *(Opsional)* Tambahkan tile **Dual Wi-Fi** di Quick Settings / Control Center untuk toggle 1-tap.

### Build dari Source / Build from Source
```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

---

## Changelog

### v2.4.1
- **Auto Primary/Secondary Interface (`wlan0 ↔ wlan1`):** Mendeteksi otomatis interface mana yang dipakai Android (`ROLE_CLIENT_PRIMARY`) dan memakai interface satunya untuk Wi-Fi ke-2 — anti bentrok saat reboot/toggle Wi-Fi.
- Perbaikan bug count JSON saat Wi-Fi ke-2 standby & label interface hardware live di UI.

### v2.4
- **Gaming Anti-Putus Watchdog (10s):** Otomatis fallback game ke `wlan0` jika `wlan1` putus agar match tidak disconnect, lalu reconnect otomatis.
- **Multi-Stream Dual Speedtest (4 stream paralel)** + deteksi otomatis **Same-ISP vs 2-ISP**.
- **Tombol Feedback WhatsApp (`0822-2360-1100`)** & link GitHub resmi di menu About.

### v2.3
- Desain ulang UI Compact & Modern (OLED Bento 1 layar) + Bilingual instan (**Indonesia / English**).
- Profil Dual Aplikasi terpisah: **Game → Wi-Fi 2** + **Download → Dual 2×** aktif bersamaan.
- Modal **About & Changelog** khusus dengan kredit **Zico Risky Alfiansyah**.

### v2.2
- Built-in Cloudflare Speedtest, Smart Ping (ICMP + TCP fallback), Live RX/TX rate, Quick Settings Tile, Auto-Boot & Flashable Module ZIP.

### v2.1 – v2.0
- Direct `wlan1` STA engine (`wpa_supplicant` + `wpactrl.dex` + `NAT MASQUERADE`), `CONNMARK` 50/50 Load Balance, dan Failover `pref 31500`.

---

## Feedback & Kontak / Contact

Punya saran, laporan bug, atau request fitur untuk perangkat lain? Hubungi langsung:
- **WhatsApp:** [**+62 822-2360-1100**](https://wa.me/6282223601100?text=Halo%20Zico%2C%20feedback%20Dual%20Wi-Fi%20Acceleration%20v2.4%3A%20)
- **GitHub Issues:** [github.com/zickalf/Dual-WiFi-Acceleration/issues](https://github.com/zickalf/Dual-WiFi-Acceleration/issues)

---

## Credits & License

- **Creator & Maintainer:** **Zico Risky Alfiansyah** ([@zickalf](https://github.com/zickalf))
- **License:** [MIT License](LICENSE)
