#!/system/bin/sh
ui_print "***********************************************"
ui_print "  Dual Wi-Fi Acceleration v2.2 (Direct DBS)    "
ui_print "  Created by Zico Risky Alfiansyah             "
ui_print "***********************************************"
ui_print "- Setting executable permissions..."
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/bin/dualwifi-ctl.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
ui_print "- Installing Dual Wi-Fi Controller App..."
if [ -f "$MODPATH/DualWiFi.apk" ]; then
  pm install -r "$MODPATH/DualWiFi.apk" >/dev/null 2>&1 && ui_print "  App installed successfully!" || ui_print "  (Install DualWiFi.apk manually after reboot)"
fi
ui_print "- Done! Reboot to activate module."
