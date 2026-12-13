package win.cheems.independent;

import java.util.*;
public final class LaunchArgumentsCheck {
    public static void main(String[] ignored) {
        var args = List.of("--username", "${auth_player_name}", "--accessToken", "${auth_access_token}",
                "--xuid", "${auth_xuid}");
        var local = Map.of("auth_player_name", "Player", "auth_access_token", "0");
        var trial = LaunchArguments.resolve(args, local, "trial");
        assert trial.equals(List.of("--username", "Player", "--accessToken", "0", "--demo", "--disableMultiplayer", "--disableChat"));
        assert LaunchArguments.resolve(args, local, "owned").equals(List.of("--username", "Player", "--accessToken", "0", "--disableMultiplayer", "--disableChat"));
        assert LaunchArguments.resolve(args, Map.of("auth_player_name","Player","auth_access_token","test", "auth_xuid","42"), "online")
                .equals(List.of("--username","Player","--accessToken","test","--xuid","42"));
        assert LaunchArguments.resolve(args, local, "local").equals(List.of("--username", "Player", "--accessToken", "0", "--disableMultiplayer", "--disableChat"));
        for (var bad : List.of(Map.of("auth_access_token","test"), Map.of("auth_access_token","0","auth_xuid","42"))) {
            try { LaunchArguments.resolve(args, bad, "local"); throw new AssertionError(); }
            catch (IllegalArgumentException expected) {}
        }
        for (String invalid : List.of("online", "", "other")) {
            try { LaunchArguments.resolve(args, local, invalid); throw new AssertionError(); }
            catch (IllegalArgumentException expected) {}
        }
    }
}
