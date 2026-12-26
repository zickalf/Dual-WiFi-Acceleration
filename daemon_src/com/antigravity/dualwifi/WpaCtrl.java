package com.antigravity.dualwifi;

import android.net.LocalSocket;
import android.net.LocalSocketAddress;

import java.io.File;
import java.io.InputStream;
import java.io.OutputStream;

public class WpaCtrl {
    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.out.println("Usage: WpaCtrl <socket_path> <cmd1> [cmd2...]");
            return;
        }
        String sockPath = args[0];
        File sockFile = new File(sockPath);
        File parentDir = sockFile.getParentFile();
        String clientDir = (parentDir != null) ? parentDir.getAbsolutePath() : "/data/vendor/wifi/wpa/sockets";
        String clientPath = clientDir + "/dw_cli_" + android.os.Process.myPid();
        File clientFile = new File(clientPath);
        clientFile.delete();

        LocalSocket s = new LocalSocket(LocalSocket.SOCKET_DGRAM);
        try {
            s.bind(new LocalSocketAddress(clientPath, LocalSocketAddress.Namespace.FILESYSTEM));
            clientFile.setReadable(true, false);
            clientFile.setWritable(true, false);
            s.connect(new LocalSocketAddress(sockPath, LocalSocketAddress.Namespace.FILESYSTEM));
            s.setSoTimeout(3000);

            OutputStream os = s.getOutputStream();
            InputStream is = s.getInputStream();
            byte[] buf = new byte[4096];

            for (int i = 1; i < args.length; i++) {
                String cmd = args[i];
                os.write(cmd.getBytes("UTF-8"));
                os.flush();
                int n = is.read(buf);
                String resp = (n > 0) ? new String(buf, 0, n, "UTF-8") : "(empty)";
                System.out.println(">>> " + cmd);
                System.out.println(resp.trim());
            }
        } finally {
            try {
                s.close();
            } catch (Throwable ignored) {}
            clientFile.delete();
        }
    }
}
