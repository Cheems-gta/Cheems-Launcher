package win.cheems.independent;

import android.content.Context;
import android.content.res.AssetManager;
import java.io.*;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.security.*;
import java.util.*;

public final class HmclRuntime {
    private HmclRuntime() {}
    private static String digest(Path file) throws IOException {
        MessageDigest md;
        try { md = MessageDigest.getInstance("SHA-256"); }
        catch (NoSuchAlgorithmException e) { throw new AssertionError(e); }
        try (InputStream in = Files.newInputStream(file)) {
            byte[] buf = new byte[32768];
            for (int n; (n=in.read(buf))>0;) md.update(buf,0,n);
        }
        StringBuilder result = new StringBuilder();
        for (byte b:md.digest()) result.append(String.format(Locale.ROOT,"%02x",b&255));
        return result.toString();
    }

    // Signed assets, isolated from the game instance and its mod search path.
    public static synchronized File prepare(Context context) throws IOException {
        AssetManager assets = context.getAssets();
        Path root = context.getCodeCacheDir().toPath().resolve("cheems-hmcl-62858009");
        Files.createDirectories(root.resolve("runtime"));
        try (BufferedReader reader = new BufferedReader(new InputStreamReader(
                assets.open("cheems-hmcl/SHA256SUMS"),StandardCharsets.UTF_8))) {
            for (String line; (line=reader.readLine())!=null;) {
                String[] parts=line.split("  ",2);
                if (parts.length!=2 || !parts[1].matches("bootstrap[.]jar|runtime/[A-Za-z0-9_.+-]+[.]jar"))
                    throw new IOException("Invalid HMCL distribution");
                Path target=root.resolve(parts[1]);
                if (Files.isRegularFile(target, LinkOption.NOFOLLOW_LINKS) && parts[0].equals(digest(target))) continue;
                Path temp=Files.createTempFile(root,"install-",".tmp");
                try (InputStream in=assets.open("cheems-hmcl/"+parts[1])) {
                    Files.copy(in,temp,StandardCopyOption.REPLACE_EXISTING);
                    if (!parts[0].equals(digest(temp))) throw new IOException("HMCL asset digest mismatch");
                    Files.move(temp,target,StandardCopyOption.ATOMIC_MOVE,StandardCopyOption.REPLACE_EXISTING);
                } finally { Files.deleteIfExists(temp); }
            }
        }
        return root.toFile();
    }
}
