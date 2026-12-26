package com.antigravity.dualwifi;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.net.Uri;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

public class MainActivity extends Activity {
    private WebView webView;

    private static final Set<String> ALLOW_SYSTEM_DL_APPS = new HashSet<>(Arrays.asList(
            "com.android.vending",
            "com.android.chrome",
            "com.google.android.youtube",
            "com.android.providers.downloads",
            "com.android.providers.downloads.ui",
            "com.google.android.apps.docs"
    ));

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        Window w = getWindow();
        w.setStatusBarColor(Color.BLACK);
        w.setNavigationBarColor(Color.BLACK);
        if (Build.VERSION.SDK_INT >= 23) {
            View decor = w.getDecorView();
            decor.setSystemUiVisibility(decor.getSystemUiVisibility() & ~View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
        }

        webView = new WebView(this);
        webView.setBackgroundColor(Color.BLACK);
        WebSettings ws = webView.getSettings();
        ws.setJavaScriptEnabled(true);
        ws.setDomStorageEnabled(true);
        ws.setAllowFileAccess(true);
        webView.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                Uri uri = request.getUrl();
                if (uri != null && ("http".equals(uri.getScheme()) || "https".equals(uri.getScheme()))) {
                    try {
                        startActivity(new Intent(Intent.ACTION_VIEW, uri));
                        return true;
                    } catch (Throwable ignored) {}
                }
                return false;
            }
        });
        webView.addJavascriptInterface(new Bridge(), "DualWifiBridge");
        setContentView(webView);

        webView.loadUrl("file:///android_asset/index.html");
    }

    private void evalJs(final String js) {
        if (webView != null) {
            webView.post(() -> webView.evaluateJavascript(js, null));
        }
    }

    public class Bridge {
        @JavascriptInterface
        public String getStatusJson() {
            String raw = RootExec.run(RootExec.CTL + " status");
            try {
                JSONObject j = new JSONObject(raw.trim());
                boolean dRun = j.optBoolean("daemonRunning", false);
                j.put("serviceRunning", dRun || DualWifiService.isRunning);
                j.put("secondaryConnected", !j.optJSONObject("wlan1").optString("ip", "").isEmpty());
                j.put("routingMode", j.optString("savedMode", DualWifiService.routingMode));
                j.put("deviceModel", Build.MANUFACTURER + " " + Build.MODEL);
                j.put("androidVer", "Android " + Build.VERSION.RELEASE);
                j.put("kernelVer", System.getProperty("os.version", ""));
                return j.toString();
            } catch (Throwable t) {
                return "{\"error\":\"" + raw.replace("\"", "'").replace("\n", " ") + "\"}";
            }
        }

        @JavascriptInterface
        public void scanWifiAsync() {
            new Thread(() -> {
                String res = RootExec.run(RootExec.CTL + " scan").trim();
                if (!res.startsWith("[")) res = "[]";
                final String payload = res;
                evalJs("window.onScanResult && window.onScanResult(" + payload + ");");
            }).start();
        }

        @JavascriptInterface
        public void pingBothAsync() {
            new Thread(() -> {
                String res = RootExec.run(RootExec.CTL + " ping").trim();
                if (!res.startsWith("{")) res = "{\"wlan0Ping\":\"--\",\"wlan1Ping\":\"--\"}";
                final String payload = res;
                evalJs("window.onPingResult && window.onPingResult(" + payload + ");");
            }).start();
        }

        @JavascriptInterface
        public void speedTestAsync() {
            new Thread(() -> {
                String res = RootExec.run(RootExec.CTL + " speedtest").trim();
                if (!res.startsWith("{")) res = "{\"wlan0Mbps\":\"0.0\",\"wlan1Mbps\":\"0.0\",\"combinedMbps\":\"0.0\"}";
                final String payload = res;
                evalJs("window.onSpeedTestResult && window.onSpeedTestResult(" + payload + ");");
            }).start();
        }

        @JavascriptInterface
        public String addAndConnectSecondary(String ssid, String security, String password, int targetBand, String mode) {
            Intent svc = new Intent(MainActivity.this, DualWifiService.class);
            svc.setAction(DualWifiService.ACTION_CONNECT);
            svc.putExtra(DualWifiService.EXTRA_SSID, ssid);
            svc.putExtra(DualWifiService.EXTRA_SEC, security);
            svc.putExtra(DualWifiService.EXTRA_PASS, password);
            svc.putExtra(DualWifiService.EXTRA_MODE, mode);
            if (Build.VERSION.SDK_INT >= 26) startForegroundService(svc);
            else startService(svc);
            return "connecting";
        }

        @JavascriptInterface
        public String startDualWifi(int targetBand, String mode) {
            Intent svc = new Intent(MainActivity.this, DualWifiService.class);
            svc.setAction(DualWifiService.ACTION_START);
            svc.putExtra(DualWifiService.EXTRA_MODE, mode);
            if (Build.VERSION.SDK_INT >= 26) startForegroundService(svc);
            else startService(svc);
            return "started";
        }

        @JavascriptInterface
        public String stopDualWifi() {
            Intent svc = new Intent(MainActivity.this, DualWifiService.class);
            svc.setAction(DualWifiService.ACTION_STOP);
            startService(svc);
            return "stopped";
        }

        @JavascriptInterface
        public String setMode(String mode) {
            DualWifiService.routingMode = mode;
            RootExec.applyRouting(mode);
            return "mode=" + mode;
        }

        @JavascriptInterface
        public String setAutoboot(boolean enabled) {
            return RootExec.run(RootExec.CTL + " autoboot " + (enabled ? "1" : "0"));
        }

        @JavascriptInterface
        public String getInstalledAppsJson(String profileType) {
            String safeType = "download".equals(profileType) ? "download" : "game";
            try {
                String savedRaw = RootExec.run(RootExec.CTL + " apps-get " + safeType).trim();
                Set<String> selected = new HashSet<>();
                if (savedRaw.startsWith("[")) {
                    JSONArray arr = new JSONArray(savedRaw);
                    for (int i = 0; i < arr.length(); i++) selected.add(arr.optString(i));
                }

                PackageManager pm = getPackageManager();
                List<ApplicationInfo> all = pm.getInstalledApplications(0);
                List<JSONObject> apps = new ArrayList<>();
                for (ApplicationInfo ai : all) {
                    if ("com.antigravity.dualwifi".equals(ai.packageName)) continue;
                    boolean isSystem = (ai.flags & ApplicationInfo.FLAG_SYSTEM) != 0;
                    boolean isUpdatedSys = (ai.flags & ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0;
                    boolean allowedSys = ALLOW_SYSTEM_DL_APPS.contains(ai.packageName);
                    if (isSystem && !isUpdatedSys && !allowedSys && !selected.contains(ai.packageName)) continue;
                    String label = pm.getApplicationLabel(ai).toString();
                    JSONObject o = new JSONObject();
                    o.put("pkg", ai.packageName);
                    o.put("name", label);
                    o.put("selected", selected.contains(ai.packageName));
                    apps.add(o);
                }
                Collections.sort(apps, new Comparator<JSONObject>() {
                    @Override
                    public int compare(JSONObject a, JSONObject b) {
                        boolean sa = a.optBoolean("selected");
                        boolean sb = b.optBoolean("selected");
                        if (sa != sb) return sa ? -1 : 1;
                        return a.optString("name").compareToIgnoreCase(b.optString("name"));
                    }
                });
                JSONArray out = new JSONArray();
                for (JSONObject o : apps) out.put(o);
                return out.toString();
            } catch (Throwable t) {
                return "[]";
            }
        }

        @JavascriptInterface
        public void openUrl(String url) {
            try {
                Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                startActivity(i);
            } catch (Throwable ignored) {}
        }

        @JavascriptInterface
        public String saveSelectedApps(String profileType, String csvPackages) {
            String safeType = "download".equals(profileType) ? "download" : "game";
            return RootExec.run(RootExec.CTL + " apps-set " + safeType + " '" + RootExec.esc(csvPackages) + "'");
        }
    }
}
