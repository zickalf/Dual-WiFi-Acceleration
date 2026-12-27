#!/system/bin/sh
# Dual Wi-Fi Acceleration Control Engine v2.4.1
# Created by Zico Risky Alfiansyah (https://github.com/zickalf/Dual-WiFi-Acceleration)
# Direct Dual-STA with Auto Primary/Secondary Interface Detection (wlan0 <-> wlan1 swap-safe)

ACTION="$1"
ARG1="$2"
ARG2="$3"
ARG3="$4"
ARG4="$5"

MOD=/data/adb/modules/dual_wifi_plato
WPACTRL="app_process64 / com.antigravity.dualwifi.WpaCtrl"
WPA_CONF=/data/local/tmp/wpa_dual_sec.conf
SEC_IF_FILE=/data/local/tmp/dualwifi_sec_iface.txt
SAVED_CONF="$MOD/wlan1_saved.conf"
GAME_APPS_FILE="$MOD/gaming_apps.list"
DL_APPS_FILE="$MOD/download_apps.list"
AUTOBOOT_FILE="$MOD/autoboot.flag"
MODEFILE=/data/local/tmp/dualwifi_mode.txt
DHCP_INFO=/data/local/tmp/wlan1_dhcp.info
ERRFILE=/data/local/tmp/dualwifi_last_err.txt

# Auto-detect busybox across KernelSU / SukiSU / BakaSU / Magisk / APatch / System
BB=""
for _cand in /data/adb/ksu/bin/busybox /data/adb/magisk/busybox /data/adb/ap/bin/busybox /system/bin/busybox /system/xbin/busybox; do
  if [ -x "$_cand" ]; then
    BB="$_cand"
    break
  fi
done
[ -z "$BB" ] && BB="busybox"

# Auto-detect wpa_supplicant binary
WPA_BIN="/vendor/bin/hw/wpa_supplicant"
for _cand in /vendor/bin/hw/wpa_supplicant /vendor/bin/wpa_supplicant /system/bin/wpa_supplicant; do
  if [ -x "$_cand" ]; then
    WPA_BIN="$_cand"
    break
  fi
done

# Auto-detect wpa socket dir
SOCK_DIR="/data/vendor/wifi/wpa/sockets"
[ -d "$SOCK_DIR" ] || SOCK_DIR="/data/misc/wifi/sockets"

# Dynamically detect Android's primary Wi-Fi interface vs secondary Dual-STA interface
# (Prevents collision when AOSP/MediaTek assigns ROLE_CLIENT_PRIMARY to wlan1 after reboot)
detect_ifaces() {
  PRI=$(cmd wifi status 2>/dev/null | awk '/ROLE_CLIENT_PRIMARY/{for(i=1;i<=NF;i++) if($i ~ /^iface=/){sub(/^iface=/,"",$i); sub(/[^a-zA-Z0-9_].*/,"",$i); print $i; exit}}')
  if [ -z "$PRI" ]; then
    if ip route show table wlan1 2>/dev/null | grep -q "default via"; then
      PRI="wlan1"
    else
      PRI="wlan0"
    fi
  fi
  if [ "$PRI" = "wlan1" ]; then
    SEC_IF="wlan0"
  else
    PRI="wlan0"
    SEC_IF="wlan1"
  fi
  SOCK="$SOCK_DIR/$SEC_IF"
}

json_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr '\n\r' '  '
}

sh_escape() {
  printf '%s' "$1" | sed "s/'/'\\\\''/g"
}

wpa_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

get_iface_ip() {
  ip -4 addr show "$1" 2>/dev/null | awk '/inet /{print $2}' | cut -d/ -f1 | head -n 1
}

get_iface_stat() {
  cat "/sys/class/net/$1/statistics/$2" 2>/dev/null || echo "0"
}

wpa_sec_cmd() {
  [ -S "$SOCK" ] || return 1
  CLASSPATH="$MOD/bin/wpactrl.dex" $WPACTRL "$SOCK" "$@" 2>/dev/null
}

is_wpa_sec_running() {
  pgrep -f "wpa_dual_sec.conf|wpa_wlan1.conf" >/dev/null 2>&1
}

ensure_default_apps() {
  if [ ! -f "$GAME_APPS_FILE" ]; then
    cat << 'EOF' > "$GAME_APPS_FILE"
com.mobile.legends
com.GoPlayGames.FCM26
com.tencent.ig
com.dts.freefireth
com.garena.game.codm
com.riotgames.league.wildrift
com.supercell.clashofclans
com.roblox.client
EOF
    chmod 644 "$GAME_APPS_FILE"
  fi
  if [ ! -f "$DL_APPS_FILE" ]; then
    cat << 'EOF' > "$DL_APPS_FILE"
com.android.vending
com.android.chrome
com.estrongs.android.pop
org.telegram.messenger
com.google.android.youtube
EOF
    chmod 644 "$DL_APPS_FILE"
  fi
}

ensure_sec_iface() {
  if ! ip link show "$SEC_IF" >/dev/null 2>&1; then
    if command -v iw >/dev/null 2>&1; then
      PHY=$(iw dev "$PRI" info 2>/dev/null | awk '/wiphy/{print "phy"$2}' | head -n 1)
      [ -z "$PHY" ] && PHY="phy0"
      iw phy "$PHY" interface add "$SEC_IF" type managed 2>/dev/null || true
    fi
  fi
  ip link show "$SEC_IF" >/dev/null 2>&1
}

connect_sec() {
  detect_ifaces
  SSID="$1"
  SEC="${2:-wpa2}"
  PASS="$3"
  MODE="${4:-gaming}"

  rm -f "$ERRFILE"

  if [ -z "$SSID" ] && [ -f "$SAVED_CONF" ]; then
    . "$SAVED_CONF"
  fi
  if [ -z "$SSID" ]; then
    MSG="Pilih jaringan Wi-Fi ke-2 dulu lewat Scan Wi-Fi ke-2"
    echo "$MSG" > "$ERRFILE"
    echo "ERR: $MSG"
    return 1
  fi

  if ! ensure_sec_iface; then
    MSG="Interface $SEC_IF tidak tersedia di kernel/driver perangkat ini"
    echo "$MSG" > "$ERRFILE"
    echo "ERR: $MSG"
    return 1
  fi

  cat << EOF > "$SAVED_CONF"
SSID='$(sh_escape "$SSID")'
SEC='$(sh_escape "$SEC")'
PASS='$(sh_escape "$PASS")'
EOF
  chmod 600 "$SAVED_CONF"
  echo "$MODE" > "$MODEFILE"
  echo "$SEC_IF" > "$SEC_IF_FILE"

  # Stop only our secondary supplicant & udhcpc — NEVER touch primary Android Wi-Fi
  pkill -f "udhcpc.*$SEC_IF" 2>/dev/null || true
  pkill -f "wpa_dual_sec.conf" 2>/dev/null || true
  pkill -f "wpa_wlan1.conf" 2>/dev/null || true
  pkill -f "MultiInternetDaemon" 2>/dev/null || true
  rm -f "$SOCK" "$DHCP_INFO"
  sleep 1

  ESC_SSID=$(wpa_escape "$SSID")
  ESC_PASS=$(wpa_escape "$PASS")

  if [ "$SEC" = "open" ] || [ -z "$PASS" ]; then
    cat << EOF > "$WPA_CONF"
ctrl_interface=$SOCK_DIR
ap_scan=1
update_config=0

network={
    ssid="$ESC_SSID"
    key_mgmt=NONE
    scan_ssid=1
}
EOF
  elif [ "$SEC" = "wpa3" ]; then
    cat << EOF > "$WPA_CONF"
ctrl_interface=$SOCK_DIR
ap_scan=1
update_config=0
pmf=2
sae_pwe=2

network={
    ssid="$ESC_SSID"
    psk="$ESC_PASS"
    key_mgmt=SAE WPA-PSK
    ieee80211w=1
    scan_ssid=1
}
EOF
  else
    cat << EOF > "$WPA_CONF"
ctrl_interface=$SOCK_DIR
ap_scan=1
update_config=0
pmf=1

network={
    ssid="$ESC_SSID"
    psk="$ESC_PASS"
    key_mgmt=WPA-PSK
    ieee80211w=1
    scan_ssid=1
}
EOF
  fi
  chmod 644 "$WPA_CONF"

  ip link set "$SEC_IF" up 2>/dev/null
  nohup "$WPA_BIN" -i "$SEC_IF" -D nl80211 -c "$WPA_CONF" >/dev/null 2>&1 </dev/null &

  for _i in 1 2 3 4 5 6 7 8; do
    [ -S "$SOCK" ] && break
    sleep 0.5
  done
  if [ ! -S "$SOCK" ]; then
    MSG="wpa_supplicant $SEC_IF gagal membuat socket"
    echo "$MSG" > "$ERRFILE"
    echo "ERR: $MSG"
    return 1
  fi

  wpa_sec_cmd "ENABLE_NETWORK 0" "SELECT_NETWORK 0" "RECONNECT" >/dev/null 2>&1

  ASSOC=0
  for _i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    if ip link show "$SEC_IF" 2>/dev/null | grep -q "LOWER_UP"; then
      ASSOC=1
      break
    fi
    sleep 1
  done
  if [ "$ASSOC" -eq 0 ]; then
    MSG="Gagal konek ke $SSID via $SEC_IF (cek sandi / sinyal / beda band)"
    echo "$MSG" > "$ERRFILE"
    echo "ERR: $MSG"
    return 1
  fi

  cat << 'EOF' > /data/local/tmp/udhcpc_sec.sh
#!/system/bin/sh
case "$1" in
  bound|renew)
    ip addr flush dev "$interface"
    ip addr add "${ip}/${mask}" dev "$interface"
    ip route flush table 1066 2>/dev/null || true
    LINK_RT=$(ip route show dev "$interface" proto kernel 2>/dev/null | head -n 1)
    [ -n "$LINK_RT" ] && ip route add $LINK_RT dev "$interface" table 1066 2>/dev/null || true
    [ -n "$router" ] && ip route add default via "$router" dev "$interface" onlink table 1066 2>/dev/null || true
    ip rule del pref 10498 2>/dev/null || true
    ip rule del pref 10499 2>/dev/null || true
    ip rule add pref 10498 oif "$interface" lookup 1066 2>/dev/null || true
    ip rule add pref 10499 from "$ip" lookup 1066 2>/dev/null || true
    echo "iface=$interface ip=$ip gw=$router mask=$mask dns=$dns" > /data/local/tmp/wlan1_dhcp.info
    ;;
esac
EOF
  chmod 755 /data/local/tmp/udhcpc_sec.sh
  "$BB" udhcpc -i "$SEC_IF" -b -t 6 -s /data/local/tmp/udhcpc_sec.sh >/dev/null 2>&1

  SEC_IP=$(get_iface_ip "$SEC_IF")
  if [ -z "$SEC_IP" ]; then
    MSG="Terhubung ke $SSID tapi gagal dapat IP DHCP ($SEC_IF)"
    echo "$MSG" > "$ERRFILE"
    echo "ERR: $MSG"
    return 1
  fi

  route_apply "$MODE" >/dev/null 2>&1
  rm -f "$ERRFILE"
  echo "OK: $SEC_IF tersambung ke $SSID ($SEC_IP)"
}

disconnect_sec() {
  detect_ifaces
  route_clear
  pkill -f "udhcpc.*$SEC_IF" 2>/dev/null || true
  pkill -f "wpa_dual_sec.conf" 2>/dev/null || true
  pkill -f "wpa_wlan1.conf" 2>/dev/null || true
  pkill -f "MultiInternetDaemon" 2>/dev/null || true
  rm -f "$SOCK" "$DHCP_INFO" "$ERRFILE" "$SEC_IF_FILE"
  ip rule del pref 10498 2>/dev/null || true
  ip rule del pref 10499 2>/dev/null || true
  ip route flush table 1066 2>/dev/null || true
  # Only flush/down SEC_IF (guaranteed != Android's PRI interface!)
  if [ "$SEC_IF" != "$PRI" ]; then
    ip addr flush dev "$SEC_IF" 2>/dev/null || true
    ip link set "$SEC_IF" down 2>/dev/null || true
  fi
  echo "stopped"
}

route_clear() {
  while ip rule del pref 10500 2>/dev/null; do :; done
  while ip rule del pref 10501 2>/dev/null; do :; done
  while ip rule del pref 31500 2>/dev/null; do :; done
  iptables -t mangle -D OUTPUT -j DW_LB 2>/dev/null || true
  iptables -t mangle -F DW_LB 2>/dev/null || true
  iptables -t mangle -X DW_LB 2>/dev/null || true
  iptables -t mangle -F DW_LB_MARK 2>/dev/null || true
  iptables -t mangle -X DW_LB_MARK 2>/dev/null || true
  iptables -t nat -D POSTROUTING -o wlan0 -j MASQUERADE 2>/dev/null || true
  iptables -t nat -D POSTROUTING -o wlan1 -j MASQUERADE 2>/dev/null || true
}

game_fallback_pri() {
  while ip rule del pref 10500 2>/dev/null; do :; done
  echo "fallback_primary"
}

setup_lb_chain_header() {
  iptables -t mangle -N DW_LB_MARK 2>/dev/null || iptables -t mangle -F DW_LB_MARK
  iptables -t mangle -A DW_LB_MARK -m conntrack --ctstate NEW -m statistic --mode nth --every 2 --packet 0 -j CONNMARK --or-mark 0x01000000
  iptables -t mangle -A DW_LB_MARK -m connmark --mark 0x01000000/0x01000000 -j MARK --or-mark 0x01000000

  iptables -t mangle -N DW_LB 2>/dev/null || iptables -t mangle -F DW_LB
  iptables -t mangle -A DW_LB -d 127.0.0.0/8 -j RETURN
  iptables -t mangle -A DW_LB -d 10.0.0.0/8 -j RETURN
  iptables -t mangle -A DW_LB -d 172.16.0.0/12 -j RETURN
  iptables -t mangle -A DW_LB -d 192.168.0.0/16 -j RETURN
  iptables -t mangle -A DW_LB -d 169.254.0.0/16 -j RETURN
  iptables -t mangle -A DW_LB -d 224.0.0.0/4 -j RETURN
}

route_apply() {
  detect_ifaces
  MODE="${1:-gaming}"
  [ "$MODE" = "speed" ] && MODE="ecmp"
  echo "$MODE" > "$MODEFILE"
  route_clear
  ensure_default_apps
  SEC_IP=$(get_iface_ip "$SEC_IF")

  if [ -z "$SEC_IP" ]; then
    echo "$SEC_IF standby"
    return 0
  fi

  iptables -t nat -C POSTROUTING -o "$SEC_IF" -j MASQUERADE 2>/dev/null || \
    iptables -t nat -A POSTROUTING -o "$SEC_IF" -j MASQUERADE 2>/dev/null

  ip rule add pref 31500 lookup 1066 2>/dev/null || true

  case "$MODE" in
    gaming)
      G_COUNT=0
      GAME_UIDS=" "
      while IFS= read -r pkg; do
        [ -z "$pkg" ] && continue
        UID_VAL=$(stat -c %u "/data/user/0/$pkg" 2>/dev/null)
        if [ -n "$UID_VAL" ]; then
          ip rule add pref 10500 uidrange "${UID_VAL}-${UID_VAL}" lookup 1066 2>/dev/null && G_COUNT=$((G_COUNT + 1))
          GAME_UIDS="${GAME_UIDS}${UID_VAL} "
        fi
      done < "$GAME_APPS_FILE"

      DL_COUNT=0
      setup_lb_chain_header
      while IFS= read -r pkg; do
        [ -z "$pkg" ] && continue
        UID_VAL=$(stat -c %u "/data/user/0/$pkg" 2>/dev/null)
        if [ -n "$UID_VAL" ]; then
          case "$GAME_UIDS" in
            *" $UID_VAL "*) continue ;;
          esac
          iptables -t mangle -A DW_LB -m owner --uid-owner "$UID_VAL" -j DW_LB_MARK 2>/dev/null && DL_COUNT=$((DL_COUNT + 1))
        fi
      done < "$DL_APPS_FILE"

      if [ "$DL_COUNT" -gt 0 ]; then
        iptables -t mangle -A OUTPUT -j DW_LB
        ip rule add pref 10501 fwmark 0x01000000/0x01000000 lookup 1066 2>/dev/null
      else
        iptables -t mangle -F DW_LB 2>/dev/null; iptables -t mangle -X DW_LB 2>/dev/null
        iptables -t mangle -F DW_LB_MARK 2>/dev/null; iptables -t mangle -X DW_LB_MARK 2>/dev/null
      fi
      echo "Applied smart dual ($G_COUNT game -> $SEC_IF + anti-drop, $DL_COUNT download -> 2x dual + failover)"
      ;;
    ecmp)
      setup_lb_chain_header
      iptables -t mangle -A DW_LB -j DW_LB_MARK
      iptables -t mangle -A OUTPUT -j DW_LB
      ip rule add pref 10501 fwmark 0x01000000/0x01000000 lookup 1066 2>/dev/null
      echo "Applied global CONNMARK 50/50 Load Balance ($PRI + $SEC_IF)"
      ;;
    failover)
      echo "Applied Anti-Putus Failover (pref 31500 -> $SEC_IF)"
      ;;
  esac
}

get_wifi_info_json() {
  detect_ifaces
  ensure_default_apps
  W0_IP=$(get_iface_ip "$PRI")
  W1_IP=$(get_iface_ip "$SEC_IF")
  W0_UP=$(cat "/sys/class/net/$PRI/operstate" 2>/dev/null || echo "down")
  W1_UP=$(cat "/sys/class/net/$SEC_IF/operstate" 2>/dev/null || echo "down")
  W0_RX=$(get_iface_stat "$PRI" rx_bytes)
  W0_TX=$(get_iface_stat "$PRI" tx_bytes)
  W1_RX=$(get_iface_stat "$SEC_IF" rx_bytes)
  W1_TX=$(get_iface_stat "$SEC_IF" tx_bytes)

  WSTAT=$(cmd wifi status 2>/dev/null)
  W0_SSID=$(echo "$WSTAT" | grep -m1 "Wifi is connected to" | sed 's/.*Wifi is connected to "\(.*\)"/\1/')
  W0_FREQ=$(echo "$WSTAT" | grep -oE 'Frequency: [0-9]+MHz' | head -n 1 | grep -oE '[0-9]+')
  W0_RSSI=$(echo "$WSTAT" | grep -oE 'RSSI: -?[0-9]+' | head -n 1 | awk '{print $2}')
  W0_SPEED=$(echo "$WSTAT" | grep -oE 'Link speed: [0-9]+Mbps' | head -n 1 | grep -oE '[0-9]+')
  W0_BAND="--"
  if [ -n "$W0_FREQ" ]; then
    if [ "$W0_FREQ" -ge 4900 ] 2>/dev/null; then W0_BAND="5 GHz"; else W0_BAND="2.4 GHz"; fi
  fi

  W1_SSID=""
  W1_FREQ=""
  W1_RSSI=""
  W1_SPEED=""
  W1_BAND="--"
  if [ -S "$SOCK" ] && is_wpa_sec_running; then
    W1_ST=$(wpa_sec_cmd "STATUS" "SIGNAL_POLL")
    W1_SSID=$(echo "$W1_ST" | grep -m1 "^ssid=" | cut -d= -f2-)
    W1_FREQ=$(echo "$W1_ST" | grep -m1 "^freq=" | cut -d= -f2-)
    [ -z "$W1_FREQ" ] && W1_FREQ=$(echo "$W1_ST" | grep -m1 "^FREQUENCY=" | cut -d= -f2-)
    W1_RSSI=$(echo "$W1_ST" | grep -m1 "^RSSI=" | cut -d= -f2-)
    W1_SPEED=$(echo "$W1_ST" | grep -m1 "^LINKSPEED=" | cut -d= -f2-)
    if [ -n "$W1_FREQ" ] && [ "$W1_FREQ" -gt 0 ] 2>/dev/null; then
      if [ "$W1_FREQ" -ge 4900 ] 2>/dev/null; then W1_BAND="5 GHz"; else W1_BAND="2.4 GHz"; fi
    fi
  fi

  RULES=$(ip rule show 2>/dev/null)
  GAMING_COUNT=$(echo "$RULES" | grep -c "^10500:" 2>/dev/null)
  [ -z "$GAMING_COUNT" ] && GAMING_COUNT=0
  DL_COUNT=$(iptables -t mangle -S DW_LB 2>/dev/null | grep -c "uid-owner" 2>/dev/null)
  [ -z "$DL_COUNT" ] && DL_COUNT=0
  GLOBAL_LB=$(iptables -t mangle -S DW_LB 2>/dev/null | grep -c "^-A DW_LB -j DW_LB_MARK" 2>/dev/null)
  [ -z "$GLOBAL_LB" ] && GLOBAL_LB=0

  ACTIVE_ROUTE="none"
  if [ "$GLOBAL_LB" -gt 0 ] 2>/dev/null; then
    ACTIVE_ROUTE="ecmp"
  elif [ "$GAMING_COUNT" -gt 0 ] 2>/dev/null || [ "$DL_COUNT" -gt 0 ] 2>/dev/null; then
    ACTIVE_ROUTE="gaming"
  elif echo "$RULES" | grep -q "^31500:"; then
    ACTIVE_ROUTE="failover"
  fi

  SAVED_SSID=""
  if [ -f "$SAVED_CONF" ]; then
    SAVED_SSID=$(awk -F"'" '/^SSID=/{print $2}' "$SAVED_CONF" 2>/dev/null)
  fi
  AUTOBOOT="false"
  [ -f "$AUTOBOOT_FILE" ] && AUTOBOOT="true"

  D_RUN="false"
  if is_wpa_sec_running; then D_RUN="true"; fi
  SAVED_MODE=$(cat "$MODEFILE" 2>/dev/null)
  [ -z "$SAVED_MODE" ] && SAVED_MODE="gaming"

  ERR_TEXT=""
  [ -f "$ERRFILE" ] && ERR_TEXT=$(cat "$ERRFILE" 2>/dev/null)

  printf '{"version":"2.4.1","multiMode":2,"daemonRunning":%s,"savedMode":"%s","activeRoute":"%s","gamingCount":%s,"downloadCount":%s,"savedSsid":"%s","autoboot":%s,"errorText":"%s","wlan0":{"iface":"%s","up":"%s","ip":"%s","ssid":"%s","freq":"%s","band":"%s","rssi":"%s","speed":"%s","rx":%s,"tx":%s},"wlan1":{"iface":"%s","up":"%s","ip":"%s","ssid":"%s","freq":"%s","band":"%s","rssi":"%s","speed":"%s","rx":%s,"tx":%s}}\n' \
    "$D_RUN" \
    "$(json_escape "$SAVED_MODE")" \
    "$ACTIVE_ROUTE" \
    "$GAMING_COUNT" \
    "$DL_COUNT" \
    "$(json_escape "$SAVED_SSID")" \
    "$AUTOBOOT" \
    "$(json_escape "$ERR_TEXT")" \
    "$(json_escape "$PRI")" \
    "$(json_escape "$W0_UP")" \
    "$(json_escape "$W0_IP")" \
    "$(json_escape "$W0_SSID")" \
    "$(json_escape "$W0_FREQ")" \
    "$(json_escape "$W0_BAND")" \
    "$(json_escape "$W0_RSSI")" \
    "$(json_escape "$W0_SPEED")" \
    "$W0_RX" \
    "$W0_TX" \
    "$(json_escape "$SEC_IF")" \
    "$(json_escape "$W1_UP")" \
    "$(json_escape "$W1_IP")" \
    "$(json_escape "$W1_SSID")" \
    "$(json_escape "$W1_FREQ")" \
    "$(json_escape "$W1_BAND")" \
    "$(json_escape "$W1_RSSI")" \
    "$(json_escape "$W1_SPEED")" \
    "$W1_RX" \
    "$W1_TX"
}

scan_wifi_json() {
  cmd wifi start-scan >/dev/null 2>&1
  sleep 2
  printf '['
  FIRST=1
  cmd wifi list-scan-results 2>/dev/null | tail -n +2 | while IFS= read -r line; do
    BSSID=$(echo "$line" | awk '{print $1}')
    FREQ=$(echo "$line" | awk '{print $2}')
    RSSI=$(echo "$line" | awk '{print $3}')
    [ -z "$FREQ" ] && continue
    FLAGS=$(echo "$line" | grep -oE '\[.*\]')
    SSID=$(echo "$line" | awk '{$1=""; $2=""; $3=""; $4=""; sub(/^[ \t]+/, ""); print}' | sed 's/[ \t]*\[.*\].*$//' | sed 's/[ \t]*$//')
    [ -z "$SSID" ] && continue
    BAND="2.4 GHz"
    if [ "$FREQ" -ge 4900 ] 2>/dev/null; then BAND="5 GHz"; fi
    SEC="open"
    if echo "$FLAGS" | grep -qiE "WPA2-PSK|WPA-PSK|PSK"; then SEC="wpa2"; fi
    if echo "$FLAGS" | grep -qi "SAE" && ! echo "$FLAGS" | grep -qi "WPA2-PSK"; then SEC="wpa3"; fi
    if [ "$FIRST" -eq 0 ]; then printf ','; fi
    FIRST=0
    printf '{"bssid":"%s","freq":%s,"band":"%s","rssi":%s,"ssid":"%s","sec":"%s"}' \
      "$(json_escape "$BSSID")" "$FREQ" "$BAND" "$RSSI" "$(json_escape "$SSID")" "$SEC"
  done
  printf ']\n'
}

measure_iface_ping() {
  IFACE="$1"
  MS=$(ping -I "$IFACE" -c 2 -i 0.3 -W 2 1.1.1.1 2>/dev/null | awk -F'/' '/rtt|round-trip/{printf "%.1f", $5}')
  if [ -z "$MS" ]; then
    TC=$(curl -s --interface "$IFACE" --max-time 3 -w "%{time_connect}" -o /dev/null http://1.1.1.1 2>/dev/null)
    if [ -n "$TC" ] && [ "$TC" != "0.000000" ] && [ "$TC" != "0.000" ]; then
      MS=$(awk -v t="$TC" 'BEGIN{if (t > 0) printf "%.1f", t*1000}')
    fi
  fi
  [ -z "$MS" ] && MS="timeout"
  echo "$MS"
}

ping_both_json() {
  detect_ifaces
  P0="--"
  P1="--"
  W0_IP=$(get_iface_ip "$PRI")
  W1_IP=$(get_iface_ip "$SEC_IF")
  [ -n "$W0_IP" ] && P0=$(measure_iface_ping "$PRI")
  [ -n "$W1_IP" ] && P1=$(measure_iface_ping "$SEC_IF")
  printf '{"wlan0Ping":"%s","wlan1Ping":"%s"}\n' "$P0" "$P1"
}

speedtest_json() {
  detect_ifaces
  URL="https://speed.cloudflare.com/__down?bytes=8000000"
  URL_HALF="https://speed.cloudflare.com/__down?bytes=6000000"
  W0_IP=$(get_iface_ip "$PRI")
  W1_IP=$(get_iface_ip "$SEC_IF")
  S0="0.0"
  S1="0.0"
  SB="0.0"
  PUB0=""
  PUB1=""
  SAME_ISP="false"

  if [ -n "$W0_IP" ]; then
    PUB0=$(curl -s --interface "$PRI" --max-time 3 https://1.1.1.1/cdn-cgi/trace 2>/dev/null | awk -F= '/^ip=/{print $2}')
    BPS0=$(curl -s --interface "$PRI" --max-time 8 -w "%{speed_download}" -o /dev/null "$URL" 2>/dev/null)
    S0=$(awk -v b="${BPS0:-0}" 'BEGIN{printf "%.1f", (b*8)/1000000}')
  fi
  if [ -n "$W1_IP" ]; then
    PUB1=$(curl -s --interface "$SEC_IF" --max-time 3 https://1.1.1.1/cdn-cgi/trace 2>/dev/null | awk -F= '/^ip=/{print $2}')
    BPS1=$(curl -s --interface "$SEC_IF" --max-time 8 -w "%{speed_download}" -o /dev/null "$URL" 2>/dev/null)
    S1=$(awk -v b="${BPS1:-0}" 'BEGIN{printf "%.1f", (b*8)/1000000}')
  fi
  if [ -n "$PUB0" ] && [ -n "$PUB1" ] && [ "$PUB0" = "$PUB1" ]; then
    SAME_ISP="true"
  fi
  if [ -n "$W0_IP" ] && [ -n "$W1_IP" ]; then
    T0A=/data/local/tmp/dw_sp0a.tmp
    T0B=/data/local/tmp/dw_sp0b.tmp
    T1A=/data/local/tmp/dw_sp1a.tmp
    T1B=/data/local/tmp/dw_sp1b.tmp
    rm -f "$T0A" "$T0B" "$T1A" "$T1B"
    (curl -s --interface "$PRI" --max-time 8 -w "%{speed_download}" -o /dev/null "$URL_HALF" 2>/dev/null > "$T0A") &
    P1=$!
    (curl -s --interface "$PRI" --max-time 8 -w "%{speed_download}" -o /dev/null "$URL_HALF" 2>/dev/null > "$T0B") &
    P2=$!
    (curl -s --interface "$SEC_IF" --max-time 8 -w "%{speed_download}" -o /dev/null "$URL_HALF" 2>/dev/null > "$T1A") &
    P3=$!
    (curl -s --interface "$SEC_IF" --max-time 8 -w "%{speed_download}" -o /dev/null "$URL_HALF" 2>/dev/null > "$T1B") &
    P4=$!
    wait "$P1" "$P2" "$P3" "$P4" 2>/dev/null
    B0A=$(cat "$T0A" 2>/dev/null); B0B=$(cat "$T0B" 2>/dev/null)
    B1A=$(cat "$T1A" 2>/dev/null); B1B=$(cat "$T1B" 2>/dev/null)
    rm -f "$T0A" "$T0B" "$T1A" "$T1B"
    SB=$(awk -v a="${B0A:-0}" -v b="${B0B:-0}" -v c="${B1A:-0}" -v d="${B1B:-0}" 'BEGIN{printf "%.1f", ((a+b+c+d)*8)/1000000}')
  fi

  printf '{"wlan0Mbps":"%s","wlan1Mbps":"%s","combinedMbps":"%s","sameIsp":%s,"pub0":"%s","pub1":"%s"}\n' \
    "$S0" "$S1" "$SB" "$SAME_ISP" "$(json_escape "$PUB0")" "$(json_escape "$PUB1")"
}

resolve_app_file() {
  if [ "$1" = "download" ] || [ "$1" = "dl" ]; then
    echo "$DL_APPS_FILE"
  else
    echo "$GAME_APPS_FILE"
  fi
}

apps_get_json() {
  ensure_default_apps
  TARGET=$(resolve_app_file "$1")
  printf '['
  FIRST=1
  while IFS= read -r pkg; do
    [ -z "$pkg" ] && continue
    if [ "$FIRST" -eq 0 ]; then printf ','; fi
    FIRST=0
    printf '"%s"' "$(json_escape "$pkg")"
  done < "$TARGET"
  printf ']\n'
}

apps_set() {
  detect_ifaces
  ensure_default_apps
  TYPE="$1"
  CSV="$2"
  if [ "$TYPE" != "game" ] && [ "$TYPE" != "download" ] && [ "$TYPE" != "dl" ]; then
    CSV="$TYPE"
    TYPE="game"
  fi
  TARGET=$(resolve_app_file "$TYPE")
  printf '%s\n' "$CSV" | tr ',' '\n' | sed '/^$/d' | sort -u > "$TARGET"
  chmod 644 "$TARGET"
  CUR_MODE=$(cat "$MODEFILE" 2>/dev/null)
  if [ "$CUR_MODE" = "gaming" ] && [ -n "$(get_iface_ip "$SEC_IF")" ]; then
    route_apply gaming >/dev/null 2>&1
  fi
  echo "OK"
}

set_autoboot() {
  if [ "$1" = "1" ] || [ "$1" = "true" ]; then
    echo "1" > "$AUTOBOOT_FILE"
    echo "autoboot=on"
  else
    rm -f "$AUTOBOOT_FILE"
    echo "autoboot=off"
  fi
}

case "$ACTION" in
  status) get_wifi_info_json ;;
  scan) scan_wifi_json ;;
  connect) connect_sec "$ARG1" "$ARG2" "$ARG3" "$ARG4" ;;
  start) connect_sec "" "" "" "${ARG1:-gaming}" ;;
  stop) disconnect_sec ;;
  route)
    if [ "$ARG1" = "clear" ]; then route_clear; else route_apply "$ARG1"; fi
    ;;
  game-fallback) game_fallback_pri ;;
  ping) ping_both_json ;;
  speedtest) speedtest_json ;;
  apps-get) apps_get_json "$ARG1" ;;
  apps-set) apps_set "$ARG1" "$ARG2" ;;
  autoboot) set_autoboot "$ARG1" ;;
  *) echo "Usage: dualwifi-ctl.sh status|scan|connect|start|stop|route|game-fallback|ping|speedtest|apps-get [game|download]|apps-set [game|download] <csv>|autoboot" ;;
esac
