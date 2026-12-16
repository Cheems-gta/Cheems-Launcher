package win.cheems.independent;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.regex.Pattern;

/** Set touch defaults once per instance, before Minecraft owns options.txt.
 * Minecraft decides when the player can step up. Never synthesize repeated jumps.
 */
final class TouchOptions {
    private TouchOptions() {}

    static boolean supportsJump(String version) {
        return version.matches("1[.][1-9][0-9](?:[. -].*)?|[2-9][0-9][.].*|(?:16w(?:2[0-9]|[3-5][0-9])|(?:1[7-9]|[2-9][0-9])w[0-9]{2})[a-z].*");
    }

    private static String setting(String text, String key, boolean enabled) {
        String value = key + ":" + enabled;
        var match = Pattern.compile("(?m)^" + key + ":[^\\r\\n]*").matcher(text);
        if (match.find()) return match.replaceAll(value);
        String eol = text.contains("\r\n") ? "\r\n" : "\n";
        return text + (text.isEmpty() || text.endsWith("\n") ? "" : eol) + value + eol;
    }

    static void initialize(File folder, String version) throws IOException {
        if (!supportsJump(version)) return;
        Path root = folder.toPath();
        Path options = root.resolve("options.txt");
        Path done = root.resolve(".cheems-touch-v1");
        if (Files.exists(done, LinkOption.NOFOLLOW_LINKS)) return;
        String original = "";
        if (Files.exists(options, LinkOption.NOFOLLOW_LINKS)) {
            if (!Files.isRegularFile(options, LinkOption.NOFOLLOW_LINKS) ||
                    Files.size(options) > 1024 * 1024) return;
            original = StandardCharsets.UTF_8.newDecoder()
                    .decode(java.nio.ByteBuffer.wrap(Files.readAllBytes(options))).toString();
        }
        String updated = setting(setting(original,"autoJump",true),"toggleSprint",false);
        if (!original.equals(updated)) {
            Path staging = Files.createTempFile(root, ".cheems-touch-", ".tmp");
            try {
                Files.write(staging, updated.getBytes(StandardCharsets.UTF_8));
                Files.move(staging, options, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            } finally {
                Files.deleteIfExists(staging);
            }
        }
        Files.createFile(done);
    }
}
