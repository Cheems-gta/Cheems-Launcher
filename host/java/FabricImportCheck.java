package win.cheems.independent;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.regex.*;
import java.util.zip.*;
import org.json.*;

/** Conservative checks for local Fabric metadata. No classes from the mod are loaded. */
final class FabricImportCheck {
    private static final String META = "fabric.mod.json";
    private static final Pattern ID = Pattern.compile("[a-z][a-z0-9_-]{1,63}");
    private static final Pattern NUMBER = Pattern.compile("[0-9]{1,8}(?:[.][0-9]{1,8}){0,3}");
    private static final Pattern TEST = Pattern.compile("(>=|<=|>|<|=)?(" + NUMBER + ")([.][xX*]|-)?");
    private final Set<String> available = new HashSet<>(Arrays.asList("java","minecraft","fabricloader"));
    private final Map<String,String> ids = new HashMap<>();
    private final Map<String, Set<String>> breaks = new HashMap<>();
    private final Set<String> added = new HashSet<>();
    private boolean complete = true;
    private int nestedBudget = 64 * 1024 * 1024;

    static void validate(File folder, String game, String loader, List<File> incoming) throws IOException {
        if (incoming.isEmpty() || !loader.equals("fabric") && !loader.equals("legacyfabric") && !loader.equals("ornithe")) return;
        FabricImportCheck check = new FabricImportCheck();
        File[] files = folder.listFiles();
        if (files == null) throw new IOException("无法检查现有 Mod");
        Set<File> batch = new HashSet<>(incoming);
        for (File file : files) {
            if (!file.getName().endsWith(".jar") || batch.contains(file) || !file.isFile()
                    || !file.equals(file.getCanonicalFile())) continue;
            try { check.index(file, false); }
            catch (IOException unreadable) { check.complete = false; }
        }
        // Check only the new declarations, after all their siblings are indexed.
        List<JSONObject> declarations = new ArrayList<>();
        for (File file : incoming) declarations.add(check.index(file, true));
        for (JSONObject mod : declarations) check.checkDependencies(mod, game);
        // Check both directions and only reject conflicts introduced by this transaction.
        for (var rule : check.breaks.entrySet()) {
            String source=rule.getKey();
            for (String target : rule.getValue()) {
                if (!source.equals(target) && check.ids.containsKey(target) &&
                        (check.added.contains(source) || check.added.contains(target)))
                    throw new IOException("Mod 冲突（" + source + " 与 " + target + "），本次未安装");
            }
        }
    }

    private JSONObject index(File file, boolean incoming) throws IOException {
        try (ZipFile archive = new ZipFile(file)) {
            ZipEntry meta = archive.getEntry(META);
            if (meta == null) throw new IOException("找不到 Fabric 模组声明");
            JSONObject mod;
            try (InputStream input = archive.getInputStream(meta)) { mod = read(input); }
            String id = mod.optString("id", "");
            String previous = ID.matcher(id).matches() ? ids.putIfAbsent(id,file.getName()) : null;
            if (previous != null && incoming)
                throw new IOException("重复的 Mod ID（" + id + "）\n" + previous + " 与 " + file.getName() + " 只能启用一个，请先停用旧版。");
            if (!"server".equals(mod.optString("environment")) && ID.matcher(id).matches()) {
                if (incoming) added.add(id);
                JSONObject rules=mod.optJSONObject("breaks");
                if (rules != null) {
                    for (Iterator<?> keys=rules.keys();keys.hasNext();) {
                        String other=(String)keys.next();
                        // "conflicts" is advisory. Do not infer a match for an unknown range.
                        if (ID.matcher(other).matches() && "*".equals(rules.opt(other)))
                            breaks.computeIfAbsent(id,unused -> new HashSet<>()).add(other);
                    }
                }
            }
            provide(mod);
            JSONArray nested = mod.optJSONArray("jars");
            if (nested != null) for (int i = 0; i < nested.length(); i++) {
                JSONObject item = nested.optJSONObject(i);
                ZipEntry entry = item == null ? null : archive.getEntry(item.optString("file",""));
                if (entry == null || nestedBudget <= 0 || entry.getSize() > nestedBudget) {
                    complete = false;
                    continue;
                }
                try (ZipInputStream in = new ZipInputStream(archive.getInputStream(entry))) {
                    indexEmbedded(in);
                } catch (IOException unreadable) { complete = false; }
            }
            return mod;
        }
    }

    private void provide(JSONObject mod) {
        if ("server".equals(mod.optString("environment"))) return;
        available.add(mod.optString("id",""));
        JSONArray aliases = mod.optJSONArray("provides");
        if (aliases != null) for (int i = 0; i < aliases.length(); i++)
            available.add(aliases.optString(i,""));
    }

    // A bundled dependency (for example a Fabric API module) may supply an ID.
    // If enumeration is incomplete, defer missing-ID decisions to the loader.
    private void indexEmbedded(ZipInputStream stream) throws IOException {
        byte[] buffer = new byte[8192];
        for (int i = 0; i < 4096 && nestedBudget > 0; i++) {
            ZipEntry entry = stream.getNextEntry();
            if (entry == null) break;
            if (META.equals(entry.getName())) {
                JSONObject mod = read(stream);
                provide(mod);
                if (mod.has("jars")) complete = false;
                return;
            }
            int count;
            while ((count = stream.read(buffer)) != -1) {
                nestedBudget -= count;
                if (nestedBudget <= 0) { complete = false; return; }
            }
        }
        complete = false;
    }

    private static JSONObject read(InputStream input) throws IOException {
        ByteArrayOutputStream bytes = new ByteArrayOutputStream();
        byte[] data = new byte[8192];
        for (int n; (n = input.read(data)) != -1;) {
            if (bytes.size() + n > 524288) throw new IOException("Fabric 模组声明过大");
            bytes.write(data,0,n);
        }
        try {
            return new JSONObject(new String(bytes.toByteArray(), StandardCharsets.UTF_8));
        } catch (JSONException | StackOverflowError malformed) {
            throw new IOException("Fabric 模组声明格式无效");
        }
    }

    private void checkDependencies(JSONObject mod, String game) throws IOException {
        JSONObject deps = mod.optJSONObject("depends");
        if (deps == null || "server".equals(mod.optString("environment"))) return;
        if (!permits(deps.opt("minecraft"), game))
            throw new IOException("Mod 声明的游戏版本与 " + game + " 不符，本次未安装");
        String major="java25".equals(GameProfiles.profile(game)) ? "25" : "21";
        Object javaRequirement=deps.opt("java");
        // Only the major version is established here, not the patch level.
        if (javaRequirement instanceof String range &&
                range.trim().matches("(?:(?:>=|<=|>|<|=)?[0-9]{1,3}\\s*)+") &&
                !permits(range, major))
            throw new IOException("Mod 要求 Java " + range + "，当前为 Java " + major + "，本次未安装");
        if (!complete) return;
        for (Iterator<?> keys = deps.keys(); keys.hasNext();) {
            String id = (String)keys.next();
            if (ID.matcher(id).matches() && !available.contains(id))
                throw new IOException("缺少必需的前置 Mod（" + id + "），本次未安装");
        }
    }

    // Arrays are alternatives, spaces mean conjunction. Never guess at unfamiliar syntax.
    private static boolean permits(Object spec, String game) {
        if (!NUMBER.matcher(game).matches()) return true;
        if (spec instanceof JSONArray list) {
            if (list.length() == 0) return true;
            for (int i=0; i<list.length(); i++) if (matches(list.opt(i), game)) return true;
            return false;
        }
        return matches(spec, game);
    }

    private static boolean matches(Object spec, String game) {
        if (!(spec instanceof String text)) return true;
        String[] actual = game.split("[.]");
        boolean ok = true;
        for (String term : text.trim().split("\\s+")) {
            Matcher m = TEST.matcher(term);
            if (!m.matches()) return true;
            String[] expected = m.group(2).split("[.]");
            String op = m.group(1) == null ? "=" : m.group(1);
            boolean prereleaseFloor = "-".equals(m.group(3));
            boolean wildcard = !prereleaseFloor && m.group(3) != null;
            if (wildcard && !op.equals("=")) return true;
            int cmp = 0;
            int length = wildcard ? expected.length : Math.max(actual.length, expected.length);
            for (int i=0; i<length && cmp==0; i++) {
                int a = i < actual.length ? Integer.parseInt(actual[i]) : 0;
                int b = i < expected.length ? Integer.parseInt(expected[i]) : 0;
                cmp = Integer.compare(a,b);
            }
            // Fabric API uses e.g. >=1.21- <1.21.2-. A final release sorts
            // after the empty prerelease of the same numeric version.
            if (cmp == 0 && prereleaseFloor) cmp = 1;
            ok &= switch (op) {
                case ">=" -> cmp >= 0;
                case ">" -> cmp > 0;
                case "<=" -> cmp <= 0;
                case "<" -> cmp < 0;
                default -> cmp == 0;
            };
        }
        return ok;
    }
}
