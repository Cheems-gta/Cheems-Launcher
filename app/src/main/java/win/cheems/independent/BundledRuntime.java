package win.cheems.independent;

import android.content.Context;
import android.os.Build;
import java.io.File;
import java.io.IOException;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

final class BundledRuntime {
    static synchronized void install(Context context) throws IOException {
        File target = GameActivity.runtimeFolder(context.getFilesDir());
        if (GameActivity.hasRuntime(target)) return;
        String abi = Build.SUPPORTED_ABIS[0];
        if (!abi.equals("arm64-v8a") && !abi.equals("x86_64")) throw new IOException("需要 64 位 ARM 或 x86 设备");
        File tmp = Files.createTempDirectory(context.getCacheDir().toPath(), "runtime-").toFile();
        try {
            byte[] buffer = new byte[65536];
            try (ZipInputStream zip = new ZipInputStream(context.getAssets().open("runtime/" + abi + ".zip"))) {
                for (ZipEntry entry; (entry = zip.getNextEntry()) != null; ) {
                    File out = new File(tmp, entry.getName()).getCanonicalFile();
                    if (!out.getPath().startsWith(tmp.getCanonicalPath() + File.separator)) throw new IOException("无效组件路径");
                    Files.createDirectories(out.getParentFile().toPath());
                    try (OutputStream stream = Files.newOutputStream(out.toPath())) {
                        for (int n; (n = zip.read(buffer)) != -1; ) stream.write(buffer, 0, n);
                    }
                }
            }
            if (!GameActivity.hasRuntime(tmp)) throw new IOException("组件缺失");
            Files.move(tmp.toPath(), target.toPath(), StandardCopyOption.ATOMIC_MOVE);
        } finally {
            if (tmp.exists()) removeTemporary(tmp);
        }
    }

    private static void removeTemporary(File file) {
        File[] children = file.listFiles();
        if (children != null) for (File child : children) removeTemporary(child);
        file.delete();
    }
}
