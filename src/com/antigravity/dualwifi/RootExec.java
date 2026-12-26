package com.antigravity.dualwifi;

import java.io.BufferedReader;
import java.io.DataOutputStream;
import java.io.InputStreamReader;

public class RootExec {
    public static final String CTL = "/data/adb/modules/dual_wifi_plato/bin/dualwifi-ctl.sh";

    public static String run(String cmd) {
        StringBuilder out = new StringBuilder();
        Process p = null;
        try {
            ProcessBuilder pb = new ProcessBuilder("su");
            pb.redirectErrorStream(true);
            p = pb.start();
            DataOutputStream os = new DataOutputStream(p.getOutputStream());
            os.writeBytes(cmd + "\nexit\n");
            os.flush();
            os.close();
            BufferedReader br = new BufferedReader(new InputStreamReader(p.getInputStream()));
            String line;
            while ((line = br.readLine()) != null) {
                out.append(line).append("\n");
            }
            br.close();
            p.waitFor();
        } catch (Throwable t) {
            return "ERR:" + t.getMessage();
        } finally {
            if (p != null) {
                try { p.destroy(); } catch (Throwable ignored) {}
            }
        }
        return out.toString();
    }

    public static String esc(String s) {
        return (s == null) ? "" : s.replace("'", "'\\''");
    }

    public static void clearRouting() {
        run(CTL + " route clear");
    }

    public static void applyRouting(String mode) {
        String safe = "failover";
        if ("gaming".equals(mode) || "ecmp".equals(mode) || "failover".equals(mode)) {
            safe = mode;
        }
        run(CTL + " route " + safe);
    }
}
