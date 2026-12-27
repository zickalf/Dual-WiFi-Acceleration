#!/system/bin/sh
MODDIR=${0%/*}

# Auto-connect Wi-Fi 2 on boot if enabled by user (swap-safe for wlan0/wlan1 primary)
if [ -f "$MODDIR/autoboot.flag" ] && [ -f "$MODDIR/wlan1_saved.conf" ]; then
  (
    i=0
    while [ $i -lt 45 ]; do
      if [ "$(getprop sys.boot_completed)" = "1" ] && (ip -4 addr show wlan0 2>/dev/null | grep -q "inet " || ip -4 addr show wlan1 2>/dev/null | grep -q "inet "); then
        sleep 4
        MODE=$(cat /data/local/tmp/dualwifi_mode.txt 2>/dev/null)
        [ -z "$MODE" ] && MODE="gaming"
        sh "$MODDIR/bin/dualwifi-ctl.sh" start "$MODE" >/dev/null 2>&1
        break
      fi
      sleep 2
      i=$((i + 1))
    done
  ) &
fi
