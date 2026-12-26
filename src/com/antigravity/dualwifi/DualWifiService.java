package com.antigravity.dualwifi;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.os.IBinder;

import org.json.JSONObject;

public class DualWifiService extends Service {
    private static final String CHANNEL_ID = "dual_wifi_channel";
    private static final int NOTIF_ID = 7701;

    public static final String ACTION_START = "com.antigravity.dualwifi.START";
    public static final String ACTION_CONNECT = "com.antigravity.dualwifi.CONNECT";
    public static final String ACTION_STOP = "com.antigravity.dualwifi.STOP";
    public static final String EXTRA_SSID = "ssid";
    public static final String EXTRA_SEC = "sec";
    public static final String EXTRA_PASS = "pass";
    public static final String EXTRA_MODE = "routing_mode";

    public static volatile boolean isRunning = false;
    public static volatile String routingMode = "gaming";

    private volatile boolean watchdogActive = false;
    private Thread watchdogThread;

    @Override
    public void onCreate() {
        super.onCreate();
        createChannel();
    }

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (intent != null && ACTION_STOP.equals(intent.getAction())) {
            isRunning = false;
            watchdogActive = false;
            new Thread(() -> RootExec.run(RootExec.CTL + " stop")).start();
            stopForeground(true);
            stopSelf();
            return START_NOT_STICKY;
        }
        String action = (intent != null) ? intent.getAction() : ACTION_START;
        String mode = (intent != null && intent.getStringExtra(EXTRA_MODE) != null)
                ? intent.getStringExtra(EXTRA_MODE) : routingMode;
        routingMode = mode;

        isRunning = true;
        if (ACTION_CONNECT.equals(action) && intent != null) {
            final String rawSsid = intent.getStringExtra(EXTRA_SSID);
            final String ssid = RootExec.esc(rawSsid);
            final String sec = RootExec.esc(intent.getStringExtra(EXTRA_SEC));
            final String pass = RootExec.esc(intent.getStringExtra(EXTRA_PASS));
            startForeground(NOTIF_ID, buildNotification("Menghubungkan wlan1 ke " + rawSsid + "..."));
            new Thread(() -> {
                String res = RootExec.run(RootExec.CTL + " connect '" + ssid + "' '" + sec + "' '" + pass + "' '" + RootExec.esc(mode) + "'");
                updateNotification(res.contains("OK:")
                        ? "Dual Wi-Fi AKTIF • wlan0 + wlan1 (" + mode.toUpperCase() + ")"
                        : "Dual Wi-Fi: " + res.trim());
                if (res.contains("OK:")) startWatchdog();
            }).start();
        } else {
            startForeground(NOTIF_ID, buildNotification("Mengaktifkan Dual Wi-Fi (" + mode.toUpperCase() + ")..."));
            new Thread(() -> {
                String res = RootExec.run(RootExec.CTL + " start '" + RootExec.esc(mode) + "'");
                updateNotification(res.contains("OK:")
                        ? "Dual Wi-Fi AKTIF • wlan0 + wlan1 (" + mode.toUpperCase() + ")"
                        : "Dual Wi-Fi: " + res.trim());
                if (res.contains("OK:")) startWatchdog();
            }).start();
        }
        return START_STICKY;
    }

    private synchronized void startWatchdog() {
        if (watchdogActive && watchdogThread != null && watchdogThread.isAlive()) return;
        watchdogActive = true;
        watchdogThread = new Thread(() -> {
            while (watchdogActive && isRunning) {
                try {
                    Thread.sleep(10000);
                    if (!watchdogActive || !isRunning) break;
                    String raw = RootExec.run(RootExec.CTL + " status");
                    JSONObject j = new JSONObject(raw.trim());
                    JSONObject w1 = j.optJSONObject("wlan1");
                    String w1Ip = (w1 != null) ? w1.optString("ip", "") : "";
                    String w1Up = (w1 != null) ? w1.optString("up", "down") : "down";
                    if ((w1Ip.isEmpty() || !"up".equalsIgnoreCase(w1Up)) && isRunning) {
                        // Instant anti-drop: release game UID rules to wlan0 immediately so active match never disconnects
                        RootExec.run(RootExec.CTL + " game-fallback");
                        updateNotification("Anti-Putus: Game dialihkan ke wlan0 • menyambung ulang wlan1...");
                        String res = RootExec.run(RootExec.CTL + " start '" + RootExec.esc(routingMode) + "'");
                        if (res.contains("OK:")) {
                            updateNotification("Dual Wi-Fi AKTIF • wlan0 + wlan1 (" + routingMode.toUpperCase() + ")");
                        }
                    }
                } catch (Throwable ignored) {}
            }
        }, "DualWifiWatchdog");
        watchdogThread.start();
    }

    private void createChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel ch = new NotificationChannel(CHANNEL_ID, "Dual Wi-Fi Acceleration", NotificationManager.IMPORTANCE_LOW);
            NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
            if (nm != null) nm.createNotificationChannel(ch);
        }
    }

    private Notification buildNotification(String text) {
        Intent open = new Intent(this, MainActivity.class);
        PendingIntent pi = PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder b = (Build.VERSION.SDK_INT >= 26)
                ? new Notification.Builder(this, CHANNEL_ID)
                : new Notification.Builder(this);
        return b.setContentTitle("Dual Wi-Fi Acceleration")
                .setContentText(text)
                .setSmallIcon(android.R.drawable.stat_notify_sync)
                .setContentIntent(pi)
                .setOngoing(true)
                .build();
    }

    private void updateNotification(String text) {
        NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        if (nm != null) nm.notify(NOTIF_ID, buildNotification(text));
    }

    @Override
    public void onDestroy() {
        isRunning = false;
        watchdogActive = false;
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
