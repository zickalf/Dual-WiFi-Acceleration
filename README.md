# Dual Wi-Fi Acceleration (Direct Dual-STA) v2.2

> **Created by [Zico Risky Alfiansyah](https://github.com/)**  
> True Dual Wi-Fi (`wlan0` 2.4 GHz + `wlan1` 5 GHz simultaneously) for rooted Android devices — inspired by HyperOS Dual Wi-Fi Acceleration (POCO X8 Pro Max / Xiaomi Flagships), with a sleek True Dark HyperOS 4 UI, Gaming Dedicated App Routing, 50/50 Load Balancing, Anti-Putus Failover, Built-in Speedtest, and Quick Settings Tile.

---

## Screenshots

| Live Dual Wi-Fi Dashboard & Speedtest | Settings, Auto-Boot & Credits |
| :---: | :---: |
| ![Dashboard](docs/screenshots/dashboard-live.png) | ![Settings](docs/screenshots/settings-credits.png) |

---

## Fitur Utama / Key Features

- **True Dual-STA (`wlan0` + `wlan1` Bersamaan):** Menghubungkan 2 jaringan Wi-Fi beda band (**2.4 GHz + 5 GHz**) secara paralel langsung lewat `wpa_supplicant` + `wpactrl.dex` + `busybox udhcpc`, sehingga tetap bekerja walau HAL vendor melaporkan `mIsDbs: false` (seperti MediaTek Dimensity 8100-Ultra / MT6895 pada Custom ROM AOSP).
- **3 Mode Percepatan Nyata (Kernel-Level):**
  1. **Gaming Mode (Dedicated Wi-Fi 2):** Mengarahkan paket aplikasi/game pilihan langsung ke `wlan1` (5 GHz, ping & jitter rendah) menggunakan `ip rule uidrange` (`pref 10500`) + `iptables NAT MASQUERADE`. Dilengkapi **Pemilih Aplikasi Custom (App Picker)** langsung dari UI!
  2. **Speed 2× (50/50 Load Balance):** Membagi koneksi baru 50/50 antara `wlan0` dan `wlan1` secara sticky per-koneksi memakai `iptables -t mangle` (`CONNMARK` + `xt_statistic` bit `0x01000000` yang aman dari konflik `netd`) — berjalan lancar bahkan pada kernel tanpa `CONFIG_IP_ROUTE_MULTIPATH`.
  3. **Failover (Anti-Putus):** Aturan fallback `pref 31500 lookup 1066` tepat di bawah `wlan0` dan di atas `unreachable`, otomatis mengambil alih koneksi bila Wi-Fi 1 terputus.
- **Built-in Live Ping & Speedtest 2 Wi-Fi:** Mengukur latency (`ping`) serta kecepatan download (Cloudflare CDN) untuk **Wi-Fi 1**, **Wi-Fi 2**, dan **Gabungan Paralel 2×** langsung di aplikasi + monitor throughput real-time (`↓ KB/s • ↑ KB/s`).
- **Auto-Reconnect Watchdog & Auto-Aktif Saat Boot:** Otomatis menyambung ulang jika `wlan1` sempat terputus, plus opsi auto-connect saat HP menyala (`service.sh`).
- **Quick Settings Tile:** Toggle Dual Wi-Fi langsung dari panel Control Center / Quick Settings Android.
- **Universal Root Support:** Mendeteksi otomatis BusyBox dari **KernelSU, SukiSU, BakaSU, Magisk, dan APatch**.

---

## Persyaratan / Requirements

1. Android 12 – 17 (Rooted dengan **Magisk / KernelSU / SukiSU / BakaSU / APatch**).
2. Perangkat dengan chip Wi-Fi yang mendukung 2 interface STA / DBS (`wlan0` + `wlan1`), misalnya **Xiaomi 12T (`plato` / MT6895)**, perangkat MediaTek Dimensity, atau Qualcomm DBS lainnya.
3. 2 jaringan Wi-Fi **beda band** (`2.4 GHz` + `5 GHz`), bisa dari router dual-band atau hotspot 5 GHz dari HP lain.

---

## Cara Install / Installation

### Cara 1 (Direkomendasikan — Flash Module ZIP)
1. Download **`DualWiFi-Acceleration-v2.2-Module.zip`** dari folder [`dist/`](dist/) atau halaman **GitHub Releases**.
2. Flash melalui **KernelSU / SukiSU / BakaSU / Magisk / APatch Manager**.
3. Reboot perangkat. Aplikasi **Dual Wi-Fi** akan otomatis terpasang (jika belum muncul, install manual `DualWiFi-v2.2.apk`).
4. Buka aplikasi **Dual Wi-Fi**, izinkan akses **Root**, tekan **Scan Wi-Fi ke-2**, pilih jaringan beda band, masukkan password, lalu tekan **Simpan & Konek**.

### Cara 2 (Build Sendiri dari Source)
Membutuhkan JDK 11+ dan Android SDK (`build-tools` + `android-34`):
```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
Output akan otomatis tersimpan di folder `dist/`:
- `dist/DualWiFi-v2.2.apk`
- `dist/DualWiFi-Acceleration-v2.2-Module.zip`

---

## Arsitektur Teknis / How It Works

```text
[Dual Wi-Fi App (WebView UI + Quick Settings Tile + Foreground Watchdog)]
       │  (su root)
       ▼
[/data/adb/modules/dual_wifi_plato/bin/dualwifi-ctl.sh]
       ├── wpa_supplicant -i wlan1 -D nl80211  ◄── wpactrl.dex (LocalSocket DGRAM)
       ├── busybox udhcpc -i wlan1 -b          ──► table 1066 (exact kernel subnet + default gw)
       ├── iptables -t nat POSTROUTING -o wlan1 -j MASQUERADE
       ├── Mode Gaming   : ip rule pref 10500 uidrange <app_uid> lookup 1066
       ├── Mode Speed 2x : iptables -t mangle DW_LB (CONNMARK + xt_statistic 50/50) -> pref 10501
       └── Mode Failover : ip rule pref 31500 lookup 1066 (fallback below netd wlan0)
```

---

## Credits & License

- **Creator & Author:** **Zico Risky Alfiansyah**
- **License:** [MIT License](LICENSE) — bebas digunakan, dimodifikasi, dan dibagikan oleh semua orang dengan mencantumkan kredit pembuat.
