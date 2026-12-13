package win.cheems.independent;

import org.jackhuang.hmcl.game.Argument;
import org.jackhuang.hmcl.game.Arguments;
import org.jackhuang.hmcl.game.CompatibilityRule;
import org.jackhuang.hmcl.game.RuledArgument;
import org.jackhuang.hmcl.game.StringArgument;

import java.util.*;

final class LaunchArguments {
    private LaunchArguments() {}

    static List<String> resolve(List<String> templates, Map<String, String> fields, String mode) {
        boolean offline = !"online".equals(mode);
        boolean trial = "trial".equals(mode);
        String token = fields.get("auth_access_token");
        boolean local = "local".equals(mode);
        if (local && (fields.containsKey("auth_xuid") || !fields.getOrDefault("clientid", "").isEmpty()))
            throw new IllegalArgumentException("Local players cannot use online identifiers");
        if ((!trial && !local && offline && !"owned".equals(mode)) || token == null || token.isEmpty()
                || offline != "0".equals(token)) throw new IllegalArgumentException("Invalid launch session");
        Map<String, String> keys = new HashMap<>();
        fields.forEach((name, value) -> keys.put("${" + name + "}", value));
        List<Argument> arguments = new ArrayList<>();
        for (int i = 0; i < templates.size(); i++) {
            String t = templates.get(i);
            if (t.equals("--xuid") && !fields.containsKey("auth_xuid")
                    && i + 1 < templates.size() && templates.get(i + 1).equals("${auth_xuid}")) {
                i++;
                continue;
            }
            if (t.equals("--demo") || t.equals("--disableMultiplayer") || t.equals("--disableChat"))
                throw new IllegalArgumentException("Session flags must come from the session");
            arguments.add(new StringArgument(t));
        }
        arguments.add(feature("is_demo_user", "--demo"));
        // Leave local menu availability to Minecraft. Do not add online credentials.
        arguments.add(feature("singleplayer_only", "--disableMultiplayer"));
        arguments.add(feature("offline", "--disableChat"));
        Map<String, Boolean> features = new HashMap<>();
        features.put("is_demo_user", trial);
        features.put("singleplayer_only", trial);
        features.put("offline", offline);
        List<String> result = Arguments.parseArguments(arguments, keys, features);
        if (result.stream().anyMatch(s -> s.contains("${"))) throw new IllegalArgumentException("Unknown launch field");
        return result;
    }

    private static Argument feature(String key, String... values) {
        return new RuledArgument(Collections.singletonList(new CompatibilityRule(
                CompatibilityRule.Action.ALLOW, Collections.singletonMap(key, true))), Arrays.asList(values));
    }
}
