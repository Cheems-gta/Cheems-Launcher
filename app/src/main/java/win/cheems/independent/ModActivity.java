package win.cheems.independent;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Spinner;
import android.widget.ArrayAdapter;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public final class ModActivity extends Activity {
    private static final String API = "https://api.modrinth.com/v2";
    private static final String VERSION = GameInstaller.VERSION;
    private static final String[] LOADERS = {"fabric", "neoforge", "forge", "quilt"};
    private static final int OPEN_MOD = 100;
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private LinearLayout rows;
    private TextView status;
    private EditText query;
    private Spinner loader;
    private Button search, installed, importButton;
    private String importLoader;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(24, 12, 24, 12);
        query = new EditText(this);
        query.setSingleLine(true);
        query.setHint("搜索 Mod · Minecraft " + VERSION);
        root.addView(query);
        loader = new Spinner(this);
        loader.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, LOADERS));
        root.addView(loader);
        LinearLayout toolbar = new LinearLayout(this);
        search = button(toolbar, "搜索", () -> search());
        installed = button(toolbar, "本地 Mod", () -> showInstalled());
        importButton = button(toolbar, "导入 JAR", () -> pickJar());
        if (state != null) importLoader = state.getString("importLoader");
        root.addView(toolbar);
        status = new TextView(this);
        root.addView(status);
        rows = new LinearLayout(this);
        rows.setOrientation(LinearLayout.VERTICAL);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(rows);
        root.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1));
        setContentView(root);
    }

    private Button button(LinearLayout parent, String title, Runnable action) {
        Button button = new Button(this);
        button.setText(title);
        button.setOnClickListener(v -> action.run());
        parent.addView(button);
        return button;
    }

    private String selectedLoader() {
        return LOADERS[loader.getSelectedItemPosition()];
    }

    private void search() {
        String term = query.getText().toString().trim();
        if (term.equals("等价交换") || term.equalsIgnoreCase("ProjectE")) {
            rows.removeAllViews();
            status.setText("ProjectE 由 CurseForge 发布");
            button(rows, "打开 ProjectE 官方项目页", () -> startActivity(new Intent(Intent.ACTION_VIEW,
                    Uri.parse("https://www.curseforge.com/minecraft/mc-mods/projecte"))));
            return;
        }
        if (term.equals("钠")) term = "Sodium";
        String platform = selectedLoader();
        String facets = new JSONArray().put(new JSONArray().put("project_type:mod"))
                .put(new JSONArray().put("versions:" + VERSION))
                .put(new JSONArray().put("categories:" + platform)).toString();
        Uri uri = Uri.parse(API + "/search").buildUpon().appendQueryParameter("query", term)
                .appendQueryParameter("limit", "20").appendQueryParameter("facets", facets).build();
        run("正在搜索 Modrinth…", () -> {
            JSONArray hits = new JSONObject(get(uri)).getJSONArray("hits");
            return () -> showHits(hits, platform);
        });
    }

    private void showHits(JSONArray hits, String platform) {
        rows.removeAllViews();
        status.setText(hits.length() == 0 ? "没有匹配的 Mod" : "选择 Mod 下载兼容文件");
        for (int i = 0; i < hits.length(); i++) {
            JSONObject hit = hits.optJSONObject(i);
            if (hit == null) continue;
            String id = hit.optString("project_id");
            if (!id.matches("[A-Za-z0-9]{1,32}")) continue;
            button(rows, hit.optString("title", id), () -> fetchFiles(id, platform));
        }
    }

    private void fetchFiles(String id, String platform) {
        Uri uri = Uri.parse(API + "/project/" + id + "/version").buildUpon()
                .appendQueryParameter("game_versions", new JSONArray().put(VERSION).toString())
                .appendQueryParameter("loaders", new JSONArray().put(platform).toString()).build();
        run("正在查找兼容文件…", () -> {
            JSONArray versions = new JSONArray(get(uri));
            if (versions.length() == 0) return () -> status.setText("没有兼容版本");
            JSONObject version = versions.getJSONObject(0);
            JSONArray files = version.getJSONArray("files");
            for (int i = 0; i < files.length(); i++) {
                JSONObject file = files.getJSONObject(i);
                String name = file.optString("filename");
                if (file.optBoolean("primary") && name.endsWith(".jar")) {
                    return () -> new AlertDialog.Builder(this).setTitle("下载 Mod")
                            .setMessage(name).setNegativeButton("取消", null)
                            .setPositiveButton("下载", (d, w) -> download(file, platform)).show();
                }
            }
            return () -> status.setText("没有可下载的主 JAR 文件");
        });
    }

    private void download(JSONObject file, String platform) {
        run("正在下载并验证 SHA-512…", () -> {
            String name = file.getString("filename");
            String hash = file.getJSONObject("hashes").getString("sha512");
            long bytes = file.getLong("size");
            Uri source = Uri.parse(file.getString("url"));
            if (!name.matches("[A-Za-z0-9_+(). -]{1,180}\\.jar") || !hash.matches("(?i)[0-9a-f]{128}")
                    || bytes <= 0 || bytes > ModFiles.MAX_SIZE || !"cdn.modrinth.com".equals(source.getHost())
                    || source.getUserInfo() != null || (source.getPort() != -1 && source.getPort() != 443)) {
                throw new IOException("Invalid Modrinth file");
            }
            File folder = folder(platform);
            if (!folder.isDirectory() && !folder.mkdirs()) throw new IOException("Cannot create mod folder");
            File temporary = File.createTempFile("download-", ".part", folder);
            try {
                fetchJar(source, temporary, hash, bytes);
                Files.move(temporary.toPath(), new File(folder, name).toPath(),
                        StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            } finally {
                temporary.delete();
            }
            return () -> status.setText("已下载并校验 " + name);
        });
    }

    private static void fetchJar(Uri source, File file, String hash, long bytes) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-512");
        long count = 0;
        HttpURLConnection conn = LauncherHttp.open(source);
        try {
            if (conn.getResponseCode() != 200) throw new IOException("Mod download failed");
            try (InputStream in = conn.getInputStream(); FileOutputStream out = new FileOutputStream(file)) {
                byte[] buffer = new byte[32768];
                for (int size; (size = in.read(buffer)) != -1; ) {
                    count += size;
                    if (count > bytes || Thread.currentThread().isInterrupted()) throw new IOException();
                    digest.update(buffer, 0, size);
                    out.write(buffer, 0, size);
                }
            }
        } finally {
            conn.disconnect();
        }
        StringBuilder actual = new StringBuilder();
        for (byte value : digest.digest()) actual.append(String.format(Locale.ROOT, "%02x", value & 255));
        if (count != bytes || !hash.equalsIgnoreCase(actual.toString())) throw new IOException("Mod hash mismatch");
    }

    private File folder(String platform) {
        return ModFiles.directory(getFilesDir(), platform);
    }

    private void showInstalled() {
        rows.removeAllViews();
        String platform = selectedLoader();
        File[] files = folder(platform).listFiles(file -> file.isFile() && file.getName().endsWith(".jar"));
        status.setText(files == null || files.length == 0 ? "当前加载器没有本地 Mod" : "选择文件移除");
        if (files == null) return;
        for (File file : files) {
            button(rows, file.getName(), () -> new AlertDialog.Builder(this).setTitle("移除 Mod")
                    .setMessage(file.getName()).setNegativeButton("取消", null)
                    .setPositiveButton("移除", (d, w) -> {
                        try {
                            ModFiles.remove(file);
                            showInstalled();
                            status.setText("已移除 " + file.getName() + "，原文件已备份");
                        } catch (IOException error) {
                            status.setText("无法移除文件");
                        }
                    }).show());
        }
    }

    private void pickJar() {
        importLoader = selectedLoader();
        Intent picker = new Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*")
                .addCategory(Intent.CATEGORY_OPENABLE);
        startActivityForResult(picker, OPEN_MOD);
    }

    @Override protected void onSaveInstanceState(Bundle state) {
        super.onSaveInstanceState(state);
        state.putString("importLoader", importLoader);
    }

    @Override protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request != OPEN_MOD || result != RESULT_OK || data == null || data.getData() == null) return;
        String platform = importLoader;
        if (platform == null) return;
        Uri uri = data.getData();
        run("正在导入 " + platform + " JAR…", () -> {
            String[] columns = {android.provider.OpenableColumns.DISPLAY_NAME};
            String name;
            try (android.database.Cursor cursor = getContentResolver().query(uri, columns, null, null, null)) {
                if (cursor == null || !cursor.moveToFirst()) return () -> status.setText("无法读取文件名");
                name = cursor.getString(0);
            }
            try (InputStream in = getContentResolver().openInputStream(uri)) {
                if (in == null) return () -> status.setText("无法读取文件");
                ModFiles.importJar(in, folder(platform), name, platform);
            } catch (java.nio.file.FileAlreadyExistsException duplicate) {
                return () -> status.setText("存在同名 Mod，请先移除旧文件");
            } catch (IOException invalid) {
                return () -> status.setText("导入失败，请检查 JAR 和所选加载器");
            }
            return () -> {
                loader.setSelection(java.util.Arrays.asList(LOADERS).indexOf(platform));
                showInstalled();
                status.setText("已导入 " + name + " · 请核对 Minecraft " + VERSION + " 兼容性");
            };
        });
    }

    private static String get(Uri uri) throws IOException {
        LauncherHttp.Response response = LauncherHttp.request(uri, null, null, null);
        if (response.status != 200) throw new IOException("Modrinth HTTP " + response.status);
        return response.body;
    }

    private interface Task { Runnable execute() throws Exception; }

    private void run(String message, Task task) {
        status.setText(message);
        search.setEnabled(false);
        installed.setEnabled(false);
        importButton.setEnabled(false);
        loader.setEnabled(false);
        rows.removeAllViews();
        worker.execute(() -> {
            Runnable result;
            try { result = task.execute(); }
            catch (Exception failure) { result = () -> status.setText("操作失败，请检查网络后重试"); }
            Runnable update = result;
            runOnUiThread(() -> {
                if (isDestroyed() || isFinishing()) return;
                search.setEnabled(true);
                installed.setEnabled(true);
                importButton.setEnabled(true);
                loader.setEnabled(true);
                update.run();
            });
        });
    }

    @Override protected void onDestroy() {
        worker.shutdownNow();
        super.onDestroy();
    }
}
