package win.cheems.independent;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

final class VanillaLaunch {
    static final String MAIN = "net.minecraft.client.main.Main";

    static final class Installation {
        final File root;
        final JSONObject metadata;
        final List<File> jars;

        Installation(File root, JSONObject metadata, List<File> jars) {
            this.root = root;
            this.metadata = metadata;
            this.jars = new ArrayList<>(jars);
        }
    }

    static final class Plan {
        final String classpath;
        // Contains the Minecraft session token. Keep in memory for the game process.
        final String[] gameArguments;
        final String logOption;

        Plan(String classpath, String[] gameArguments, String logOption) {
            this.classpath = classpath;
            this.gameArguments = gameArguments;
            this.logOption = logOption;
        }
    }

    static Plan prepare(Installation game, MicrosoftLogin.Session account) throws Exception {
        if (!account.isCurrent() || account.accessToken.isEmpty()) {
            throw new IOException("Game session expired");
        }
        JSONObject meta = game.metadata;
        if (!GameInstaller.VERSION.equals(meta.getString("id"))
                || !MAIN.equals(meta.getString("mainClass"))
                || meta.getJSONObject("javaVersion").getInt("majorVersion") != 21) {
            throw new IOException("Unsupported Minecraft version or entry point");
        }

        File root = game.root.getCanonicalFile();
        String assetIndex = meta.getJSONObject("assetIndex").getString("id");
        Map<String, String> arguments = new HashMap<>();
        arguments.put("${auth_player_name}", account.name);
        arguments.put("${auth_uuid}", account.id);
        arguments.put("${auth_access_token}", account.accessToken);
        arguments.put("${auth_xuid}", account.xboxUserId);
        arguments.put("${clientid}", account.clientId);
        arguments.put("${user_type}", "msa");
        arguments.put("${version_name}", GameInstaller.VERSION);
        arguments.put("${version_type}", meta.getString("type"));
        arguments.put("${game_directory}", root.getPath());
        arguments.put("${assets_root}", new File(root, "assets").getPath());
        arguments.put("${assets_index_name}", assetIndex);

        JSONArray entries = meta.getJSONObject("arguments").getJSONArray("game");
        List<String> resolved = new ArrayList<>();
        for (int i = 0; i < entries.length(); i++) {
            Object entry = entries.get(i);
            // 1.21.1 feature-gated arguments are optional. Default all features off.
            if (!(entry instanceof String)) continue;
            String value = (String) entry;
            if (value.startsWith("${")) {
                value = arguments.get(value);
                if (value == null) throw new IOException("Unknown launch variable");
            }
            resolved.add(value);
        }

        List<String> classpath = new ArrayList<>();
        for (File entry : game.jars) {
            File jar = entry.getCanonicalFile();
            if (!jar.isFile() || !jar.getPath().startsWith(root.getPath() + File.separator)
                    || jar.getPath().indexOf(File.pathSeparatorChar) >= 0) {
                throw new IOException("Missing or invalid game dependency");
            }
            classpath.add(jar.getPath());
        }
        if (classpath.isEmpty()) throw new IOException("Missing game client");
        String loggingOption = "";
        JSONObject logging = meta.optJSONObject("logging");
        if (logging != null && logging.has("client")) {
            JSONObject config = logging.getJSONObject("client").getJSONObject("file");
            String name = config.getString("id");
            if (!name.matches("[A-Za-z0-9_.-]{1,80}") || name.contains("..")) {
                throw new IOException("Invalid logging configuration");
            }
            File verified = new File(root, "assets/log_configs/" + name);
            if (!verified.isFile()) throw new IOException("Missing logging configuration");
            loggingOption = "-Dlog4j.configurationFile=" + verified.toURI().toASCIIString();
        }
        return new Plan(String.join(File.pathSeparator, classpath), resolved.toArray(new String[0]), loggingOption);
    }
}
