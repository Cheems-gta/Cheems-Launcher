package win.cheems.independent;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.regex.*;
import java.util.zip.*;
import org.json.*;

/** Only compare explicit top-level identities in the selected instance. No mod code runs here. */
final class ModIdentityCheck {
    private static final int LIMIT = 512 * 1024;
    private static final Pattern ID = Pattern.compile("[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}");
    private static final Pattern TOML_ID = Pattern.compile("modId\\s*=\\s*([\"'])([A-Za-z0-9_.-]+)\\1\\s*(?:#.*)?");
    private static final Pattern MODS = Pattern.compile("\\[\\[\\s*mods\\s*]]\\s*(?:#.*)?");

    static void validate(File folder, String game, String loader, List<File> incoming) throws IOException {
        if (incoming.isEmpty()) return;
        if ("fabric".equals(loader) || "legacyfabric".equals(loader) || "ornithe".equals(loader)) {
            FabricImportCheck.validate(folder, game, loader, incoming);
            return;
        }
        File[] active = folder.listFiles(f -> f.isFile() && (f.getName().endsWith(".jar")
                || ("liteloader".equals(loader) && f.getName().endsWith(".litemod"))));
        if (active == null) throw new IOException("无法检查现有 Mod");
        Map<String,String> owners = new HashMap<>();
        Set<File> batch = new HashSet<>(incoming);
        for (File file : active) {
            if (batch.contains(file) || !file.equals(file.getCanonicalFile())) continue;
            for (String id : identities(file,loader,game)) owners.putIfAbsent(id,file.getName());
        }
        for (File file : incoming) {
            for (String id : identities(file,loader,game)) {
                String previous = owners.putIfAbsent(id,file.getName());
                if (previous != null) throw new IOException("重复的 Mod ID（" + id + "）\n"
                        + previous + " 与 " + file.getName() + " 只能启用一个，请先停用旧版。");
            }
        }
    }

    static Set<String> identities(File file,String loader,String game) {
        Set<String> found = new HashSet<>();
        try (ZipFile archive = new ZipFile(file)) {
            switch (loader) {
                case "fabric":
                    add(found,new JSONObject(read(archive,"fabric.mod.json")),"id");
                    break;
                case "quilt": {
                    if (archive.getEntry("quilt.mod.json") != null) {
                        JSONObject root = new JSONObject(read(archive,"quilt.mod.json"));
                        add(found,root.optJSONObject("quilt_loader"),"id");
                    } else add(found,new JSONObject(read(archive,"fabric.mod.json")),"id");
                    break;
                }
                case "liteloader":
                    add(found,new JSONObject(read(archive,"litemod.json")),"name");
                    break;
                case "forge":
                case "neoforge":
                    if ("forge".equals(loader) && ModLibrary.launchWrapperForge(game)) {
                        Object root = new JSONTokener(read(archive,"mcmod.info")).nextValue();
                        if (root instanceof JSONObject obj) {
                            if (obj.has("modList")) root = obj.optJSONArray("modList");
                            else add(found,obj,"modid");
                        }
                        if (root instanceof JSONArray list) {
                            for (int i=0; i<list.length(); i++) add(found,list.optJSONObject(i),"modid");
                        }
                    } else {
                        String path = "neoforge".equals(loader) && archive.getEntry("META-INF/neoforge.mods.toml") != null
                                ? "META-INF/neoforge.mods.toml" : "META-INF/mods.toml";
                        declarations(found,read(archive,path));
                    }
                    break;
                default: break;
            }
        } catch (JSONException | IOException | StackOverflowError unknown) {
            // Preserve loader-specific handling of missing, malformed or unsupported declarations.
            return Collections.emptySet();
        }
        return found;
    }

    private static void add(Set<String> ids,JSONObject obj,String field) {
        if (obj == null) return;
        Object value = obj.opt(field);
        if (value instanceof String id && ID.matcher(id).matches()) ids.add(id);
    }

    // Accept common single-line [[mods]] IDs only. Dependencies and free text never own IDs.
    private static void declarations(Set<String> ids,String source) throws IOException {
        boolean mods = false;
        String multiline = null;
        try (BufferedReader input = new BufferedReader(new StringReader(source))) {
            for (String row; (row = input.readLine()) != null;) {
                String line = row.trim();
                if (multiline != null) {
                    if (line.contains(multiline)) multiline = null;
                    continue;
                }
                if (line.isEmpty() || line.startsWith("#")) continue;
                if (line.startsWith("[")) {
                    mods = MODS.matcher(line).matches();
                    continue;
                }
                int eq = line.indexOf('=');
                if (eq < 0) continue;
                String value = line.substring(eq+1).trim();
                if (value.startsWith("\"\"\"") || value.startsWith("'''")) {
                    String delimiter = value.substring(0,3);
                    if (!value.substring(3).contains(delimiter)) multiline = delimiter;
                } else if (mods) {
                    Matcher m = TOML_ID.matcher(line);
                    if (m.matches() && ID.matcher(m.group(2)).matches()) ids.add(m.group(2));
                }
            }
        }
    }

    private static String read(ZipFile archive,String path) throws IOException {
        ZipEntry entry = archive.getEntry(path);
        if (entry == null || entry.getSize() > LIMIT) throw new IOException();
        try (InputStream in = archive.getInputStream(entry)) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            for (int n; (n = in.read(buf)) != -1;) {
                if (out.size()+n > LIMIT) throw new IOException();
                out.write(buf,0,n);
            }
            return new String(out.toByteArray(),StandardCharsets.UTF_8);
        }
    }
}
