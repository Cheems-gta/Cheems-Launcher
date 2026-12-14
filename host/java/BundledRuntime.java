package win.cheems.independent;

import android.content.Context;
import android.os.Build;
import java.io.*;
import java.nio.charset.StandardCharsets;

final class BundledRuntime {
    static void install(Context context, int major) throws IOException {
        String abi = Build.SUPPORTED_ABIS[0];
        if (!abi.equals("arm64-v8a") && !abi.equals("x86_64")) throw new IOException("需要 64 位 ARM 或 x86 设备");
        String asset = "runtime/" + abi + (major == 25 ? "-25.zip" : ".zip");
        try (var reader = new BufferedReader(new InputStreamReader(
                context.getAssets().open(asset + ".sha256"), StandardCharsets.US_ASCII))) {
            String hash = reader.readLine();
            if (hash == null || !hash.matches("[0-9a-f]{64}")) throw new IOException("无效的运行包校验和");
            RuntimeStore.install(GameActivity.runtimeFolder(context.getFilesDir(), major), hash,
                    () -> context.getAssets().open(asset));
        }
    }
}
