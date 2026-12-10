package win.cheems.independent;

import android.net.Uri;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

final class LauncherHttp {
    static final String AGENT = "Cheems-gta/Cheems-Launcher (https://github.com/Cheems-gta/Cheems-Launcher)";

    static final class Response {
        final int status;
        final String body;

        Response(int status, String body) {
            this.status = status;
            this.body = body;
        }
    }

    static HttpURLConnection open(Uri uri) throws IOException {
        if (!"https".equals(uri.getScheme())) throw new IOException("HTTPS required");
        HttpURLConnection conn = (HttpURLConnection) new URL(uri.toString()).openConnection();
        conn.setConnectTimeout(15000);
        conn.setReadTimeout(15000);
        conn.setInstanceFollowRedirects(false);
        conn.setRequestProperty("User-Agent", AGENT);
        return conn;
    }

    static Response request(Uri uri, String type, String data, String bearer) throws IOException {
        HttpURLConnection conn = open(uri);
        try {
            conn.setRequestProperty("Accept", "application/json");
            if (bearer != null) conn.setRequestProperty("Authorization", "Bearer " + bearer);
            if (data != null) {
                conn.setRequestMethod("POST");
                conn.setDoOutput(true);
                conn.setRequestProperty("Content-Type", type);
                byte[] bytes = data.getBytes(StandardCharsets.UTF_8);
                conn.setFixedLengthStreamingMode(bytes.length);
                try (OutputStream out = conn.getOutputStream()) { out.write(bytes); }
            }
            int status = conn.getResponseCode();
            try (InputStream in = status >= 400 ? conn.getErrorStream() : conn.getInputStream()) {
                ByteArrayOutputStream output = new ByteArrayOutputStream();
                byte[] buffer = new byte[8192];
                if (in != null) {
                    for (int size; (size = in.read(buffer)) != -1; ) {
                        if (output.size() + size > 4 * 1024 * 1024) throw new IOException("Response too large");
                        output.write(buffer, 0, size);
                    }
                }
                return new Response(status, output.toString("UTF-8"));
            }
        } finally {
            conn.disconnect();
        }
    }

    static JSONObject object(Object... entries) throws org.json.JSONException {
        JSONObject result = new JSONObject();
        for (int i = 0; i < entries.length; i += 2) result.put((String) entries[i], entries[i + 1]);
        return result;
    }
}
