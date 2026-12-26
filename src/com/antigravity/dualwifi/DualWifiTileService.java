package com.antigravity.dualwifi;

import android.content.Intent;
import android.os.Build;
import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;

import org.json.JSONObject;

public class DualWifiTileService extends TileService {
    @Override
    public void onStartListening() {
        super.onStartListening();
        refreshTile();
    }

    @Override
    public void onClick() {
        super.onClick();
        Tile t = getQsTile();
        boolean turnOn = (t == null || t.getState() != Tile.STATE_ACTIVE);
        Intent svc = new Intent(this, DualWifiService.class);
        if (turnOn) {
            svc.setAction(DualWifiService.ACTION_START);
            svc.putExtra(DualWifiService.EXTRA_MODE, DualWifiService.routingMode);
            if (Build.VERSION.SDK_INT >= 26) startForegroundService(svc);
            else startService(svc);
            if (t != null) {
                t.setState(Tile.STATE_ACTIVE);
                if (Build.VERSION.SDK_INT >= 29) t.setSubtitle("Menghubungkan...");
                t.updateTile();
            }
        } else {
            svc.setAction(DualWifiService.ACTION_STOP);
            startService(svc);
            if (t != null) {
                t.setState(Tile.STATE_INACTIVE);
                if (Build.VERSION.SDK_INT >= 29) t.setSubtitle("Nonaktif");
                t.updateTile();
            }
        }
    }

    private void refreshTile() {
        new Thread(() -> {
            try {
                String raw = RootExec.run(RootExec.CTL + " status");
                JSONObject j = new JSONObject(raw.trim());
                JSONObject w1 = j.optJSONObject("wlan1");
                String w1Ip = (w1 != null) ? w1.optString("ip", "") : "";
                String w1Ssid = (w1 != null) ? w1.optString("ssid", "") : "";
                boolean active = !w1Ip.isEmpty();
                Tile t = getQsTile();
                if (t != null) {
                    t.setState(active ? Tile.STATE_ACTIVE : Tile.STATE_INACTIVE);
                    if (Build.VERSION.SDK_INT >= 29) {
                        t.setSubtitle(active ? (w1Ssid.isEmpty() ? "Aktif" : w1Ssid) : "Nonaktif");
                    }
                    t.updateTile();
                }
            } catch (Throwable ignored) {}
        }).start();
    }
}
