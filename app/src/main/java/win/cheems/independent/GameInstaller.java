package win.cheems.independent;

import android.net.Uri;
import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorCompletionService;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

final class GameInstaller {
    static final String VERSION = "1.21.1";
    private static final Uri MANIFEST = Uri.parse(
            "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json");
    private static final long MAX_FILE = 512L * 1024 * 1024;
    private static final Object INSTALL_LOCK = new Object();
    private final File root;

    interface Progress {
        void update(String text);
    }

    GameInstaller(File root) {
        this.root = root;
    }

    VanillaLaunch.Installation install(Progress progress) throws Exception {
        synchronized (INSTALL_LOCK) {
            if (Thread.currentThread().isInterrupted()) throw new InterruptedException();
            return installFiles(progress);
        }
    }

    private VanillaLaunch.Installation installFiles(Progress progress) throws Exception {
        progress.update("正在读取 Mojang 版本清单…");
        LauncherHttp.Response response = LauncherHttp.request(MANIFEST, null, null, null);
        if (response.status != 200) throw new IOException("版本清单 HTTP " + response.status);
        JSONArray versions = new JSONObject(response.body).getJSONArray("versions");
        JSONObject version = null;
        for (int i = 0; i < versions.length(); i++) {
            JSONObject entry = versions.getJSONObject(i);
            if (VERSION.equals(entry.optString("id"))) {
                version = entry;
                break;
            }
        }
        if (version == null) throw new IOException("找不到官方版本 " + VERSION);
        String directory = "versions/" + VERSION + "/";
        String versionPath = directory + VERSION + ".json";
        File metadata = fetch(new GameFile(versionPath, version.getString("url"), version.getString("sha1"), -1));
        JSONObject details = read(metadata);
        if (!VERSION.equals(details.getString("id"))) throw new IOException("版本数据不匹配");
        JSONObject assetIndex = details.getJSONObject("assetIndex");
        String indexId = assetIndex.getString("id");
        if (!indexId.matches("[a-zA-Z0-9_-]{1,48}")) throw new IOException("资源索引名称无效");
        File index = fetch(GameFile.from("assets/indexes/" + indexId + ".json", assetIndex));

        Map<String, GameFile> files = new LinkedHashMap<>();
        add(files, GameFile.from(directory + VERSION + ".jar",
                details.getJSONObject("downloads").getJSONObject("client")));
        JSONArray libraries = details.getJSONArray("libraries");
        for (int i = 0; i < libraries.length(); i++) {
            JSONObject library = libraries.getJSONObject(i);
            if (!portable(library)) continue;
            JSONObject artifact = library.getJSONObject("downloads").optJSONObject("artifact");
            if (artifact != null) add(files, GameFile.from("libraries/" + artifact.getString("path"), artifact));
        }
        JSONObject logging = details.optJSONObject("logging");
        if (logging != null && logging.has("client")) {
            JSONObject config = logging.getJSONObject("client").getJSONObject("file");
            add(files, GameFile.from("assets/log_configs/" + config.getString("id"), config));
        }
        JSONObject objects = read(index).getJSONObject("objects");
        java.util.Iterator<String> keys = objects.keys();
        while (keys.hasNext()) {
            JSONObject info = objects.getJSONObject(keys.next());
            String hash = info.getString("hash");
            if (!hash.matches("[a-f0-9]{40}")) throw new IOException("资源校验值无效");
            String path = hash.substring(0, 2) + "/" + hash;
            add(files, new GameFile("assets/objects/" + path,
                    "https://resources.download.minecraft.net/" + path, hash, info.getLong("size")));
        }
        fetchAll(new ArrayList<>(files.values()), progress);
        List<File> jars = new ArrayList<>();
        jars.add(new File(root, directory + VERSION + ".jar"));
        for (GameFile file : files.values()) {
            if (file.path.startsWith("libraries/") && file.path.endsWith(".jar")) {
                jars.add(new File(root, file.path));
            }
        }
        return new VanillaLaunch.Installation(root, details, jars);
    }

    private static void add(Map<String, GameFile> files, GameFile file) throws IOException {
        GameFile before = files.putIfAbsent(file.path, file);
        if (before != null && (!before.hash.equals(file.hash) || before.size != file.size)) {
            throw new IOException("文件清单存在冲突");
        }
    }

    private static boolean portable(JSONObject library) throws Exception {
        if (library.getString("name").contains(":natives-")) return false;
        JSONArray rules = library.optJSONArray("rules");
        if (rules == null) return true;
        boolean allowed = false;
        for (int i = 0; i < rules.length(); i++) {
            JSONObject rule = rules.getJSONObject(i);
            JSONObject os = rule.optJSONObject("os");
            if (os != null && (!"linux".equals(os.optString("name", "linux"))
                    || os.has("version") || !os.optString("arch", "arm64").matches("arm64|aarch64"))) continue;
            JSONObject features = rule.optJSONObject("features");
            if (features != null) {
                java.util.Iterator<String> names = features.keys();
                boolean featureRequired = false;
                while (names.hasNext()) featureRequired |= features.optBoolean(names.next());
                if (featureRequired) continue;
            }
            allowed = "allow".equals(rule.getString("action"));
        }
        return allowed;
    }

    private void fetchAll(List<GameFile> files, Progress progress) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(6);
        ExecutorCompletionService<File> jobs = new ExecutorCompletionService<>(pool);
        try {
            int next = 0;
            while (next < Math.min(6, files.size())) {
                GameFile file = files.get(next++);
                jobs.submit(() -> fetch(file));
            }
            for (int done = 1; done <= files.size(); done++) {
                jobs.take().get();
                if (next < files.size()) {
                    GameFile file = files.get(next++);
                    jobs.submit(() -> fetch(file));
                }
                if (done == 1 || done % 25 == 0 || done == files.size()) {
                    progress.update("下载并校验游戏文件 " + done + " / " + files.size());
                }
            }
        } catch (ExecutionException error) {
            throw new IOException(error.getCause());
        } finally {
            pool.shutdownNow();
            // Wait for interrupted workers before the activity allows another installation.
            while (!pool.isTerminated()) {
                pool.awaitTermination(1, java.util.concurrent.TimeUnit.SECONDS);
            }
        }
    }

    private File fetch(GameFile item) throws Exception {
        File target = new File(root, item.path);
        if (target.isFile() && (item.size < 0 || target.length() == item.size)) {
            try (InputStream in = Files.newInputStream(target.toPath())) {
                if (verify(in, null, item)) return target;
            }
        }
        File parent = target.getParentFile();
        if (!parent.isDirectory() && !parent.mkdirs() && !parent.isDirectory()) throw new IOException("无法创建游戏目录");
        File temporary = File.createTempFile(".download-", ".part", parent);
        HttpURLConnection conn = null;
        try {
            conn = LauncherHttp.open(item.uri);
            if (conn.getResponseCode() != 200) throw new IOException("游戏下载 HTTP " + conn.getResponseCode());
            try (InputStream in = conn.getInputStream(); FileOutputStream out = new FileOutputStream(temporary)) {
                if (!verify(in, out, item)) throw new IOException("游戏文件校验失败");
            }
            Files.move(temporary.toPath(), target.toPath(),
                    StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            return target;
        } finally {
            if (conn != null) conn.disconnect();
            Files.deleteIfExists(temporary.toPath());
        }
    }

    private static boolean verify(InputStream in, FileOutputStream out, GameFile file) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-1");
        long count = 0;
        long limit = file.size < 0 ? 4 * 1024 * 1024 : file.size;
        byte[] buffer = new byte[32768];
        for (int size; (size = in.read(buffer)) != -1; ) {
            if (Thread.currentThread().isInterrupted()) throw new InterruptedException();
            count += size;
            if (count > limit) return false;
            digest.update(buffer, 0, size);
            if (out != null) out.write(buffer, 0, size);
        }
        StringBuilder hex = new StringBuilder(40);
        for (byte value : digest.digest()) {
            hex.append(Character.forDigit((value & 255) >>> 4, 16));
            hex.append(Character.forDigit(value & 15, 16));
        }
        return (file.size < 0 || count == file.size) && file.hash.contentEquals(hex);
    }

    private static JSONObject read(File file) throws Exception {
        if (file.length() > 4 * 1024 * 1024) throw new IOException("游戏清单过大");
        return new JSONObject(new String(Files.readAllBytes(file.toPath()), StandardCharsets.UTF_8));
    }

    private static final class GameFile {
        final String path, hash;
        final Uri uri;
        final long size;

        GameFile(String path, String url, String hash, long size) throws IOException {
            this.path = path;
            this.hash = hash;
            this.size = size;
            uri = Uri.parse(url);
            String host = uri.getHost();
            if (!path.matches("[a-zA-Z0-9_+./-]+") || path.startsWith("/") || path.contains("..")
                    || !hash.matches("[a-f0-9]{40}") || size < -1 || size > MAX_FILE
                    || !"https".equals(uri.getScheme()) || uri.getUserInfo() != null
                    || (uri.getPort() != -1 && uri.getPort() != 443)
                    || host == null || !host.matches("piston-(meta|data)\\.mojang\\.com|libraries\\.minecraft\\.net|resources\\.download\\.minecraft\\.net")) {
                throw new IOException("官方文件清单包含无效条目");
            }
        }

        static GameFile from(String path, JSONObject meta) throws Exception {
            long size = meta.getLong("size");
            if (size < 0) throw new IOException("文件长度无效");
            return new GameFile(path, meta.getString("url"), meta.getString("sha1"), size);
        }
    }
}
