package win.cheems.independent;

import android.net.Uri;
import android.os.SystemClock;
import org.json.JSONArray;
import org.json.JSONObject;

import java.io.IOException;

import static win.cheems.independent.LauncherHttp.object;

final class MicrosoftLogin {
    private static final String AUTH = "https://login.microsoftonline.com/consumers/oauth2/v2.0/";
    private static final String MC = "https://api.minecraftservices.com";

    interface CodeListener { void onCode(String userCode, Uri verification); }

    static final class Session {
        final String name, id, accessToken, xboxUserId, clientId;
        final long expiresAt;

        Session(String name, String id, String accessToken, String xboxUserId, String clientId, long expiresAt) {
            this.name = name;
            this.id = id;
            this.accessToken = accessToken;
            this.xboxUserId = xboxUserId;
            this.clientId = clientId;
            this.expiresAt = expiresAt;
        }

        boolean isCurrent() {
            return SystemClock.elapsedRealtime() < expiresAt;
        }
    }

    static final class Failure extends IOException {
        Failure(String message) { super(message); }
    }

    static Session signIn(String clientId, CodeListener listener) throws Exception {
        if (clientId.isEmpty()) throw new Failure("此构建缺少微软应用 ID");
        JSONObject device = checked("微软设备码", form("devicecode", "client_id", clientId,
                "scope", "XboxLive.signin"));
        String userCode = device.getString("user_code");
        Uri verification = Uri.parse(device.getString("verification_uri"));
        String host = verification.getHost();
        boolean trusted = "microsoft.com".equals(host) || "www.microsoft.com".equals(host)
                || "login.microsoftonline.com".equals(host) || "login.live.com".equals(host);
        if (!trusted || !"https".equals(verification.getScheme()) || verification.getUserInfo() != null
                || (verification.getPort() != -1 && verification.getPort() != 443)
                || verification.getQuery() != null || verification.getFragment() != null) {
            throw new Failure("微软验证页面地址无效");
        }
        int interval = device.getInt("interval");
        int expires = device.getInt("expires_in");
        if (!userCode.matches("[A-Za-z0-9-]{1,32}") || interval < 1 || interval > 60
                || expires < 1 || expires > 1800) throw new Failure("设备码响应无效");
        listener.onCode(userCode, verification);
        long deadline = SystemClock.elapsedRealtime() + expires * 1000L;
        while (true) {
            long delay = interval * 1000L;
            if (SystemClock.elapsedRealtime() + delay >= deadline) throw new Failure("设备码已过期");
            Thread.sleep(delay);
            LauncherHttp.Response token = form("token", "client_id", clientId,
                    "grant_type", "urn:ietf:params:oauth:grant-type:device_code",
                    "device_code", device.getString("device_code"));
            if (token.status == 200) {
                return verify(new JSONObject(token.body).getString("access_token"), clientId);
            }
            JSONObject error = token.status == 400 ? new JSONObject(token.body) : new JSONObject();
            String code = error.optString("error");
            if ("authorization_pending".equals(code)) continue;
            if ("slow_down".equals(code)) {
                interval += 5;
                continue;
            }
            throw failure("微软令牌", token);
        }
    }

    private static LauncherHttp.Response form(String endpoint, String... pairs) throws IOException {
        Uri.Builder form = new Uri.Builder();
        for (int i = 0; i < pairs.length; i += 2) form.appendQueryParameter(pairs[i], pairs[i + 1]);
        return LauncherHttp.request(Uri.parse(AUTH + endpoint), "application/x-www-form-urlencoded",
                form.build().getEncodedQuery(), null);
    }

    private static Session verify(String msa, String clientId) throws Exception {
        JSONObject xbox = post("Xbox 登录", "https://user.auth.xboxlive.com/user/authenticate",
                object("Properties", object("AuthMethod", "RPS", "SiteName", "user.auth.xboxlive.com",
                        "RpsTicket", "d=" + msa), "RelyingParty", "http://auth.xboxlive.com", "TokenType", "JWT"));
        JSONObject xsts = post("Xbox 游戏授权", "https://xsts.auth.xboxlive.com/xsts/authorize",
                object("Properties", object("SandboxId", "RETAIL", "UserTokens",
                        new JSONArray().put(xbox.getString("Token"))),
                        "RelyingParty", "rp://api.minecraftservices.com/", "TokenType", "JWT"));
        String hash = userHash(xsts);
        if (hash.isEmpty() || !hash.equals(userHash(xbox))) throw new Failure("Xbox 账号校验失败");
        JSONObject game = post("Minecraft 登录", MC + "/authentication/login_with_xbox",
                object("identityToken", "XBL3.0 x=" + hash + ";" + xsts.getString("Token")));
        String token = game.getString("access_token");
        int expires = game.getInt("expires_in");
        if (expires <= 0 || expires > 604800 || token.isEmpty()) throw new Failure("Minecraft 会话无效");
        long expiresAt = SystemClock.elapsedRealtime() + expires * 1000L;
        JSONArray items = get("Java 版资格", "/entitlements/mcstore", token).getJSONArray("items");
        boolean ownsJava = false;
        for (int i = 0; i < items.length(); i++) {
            String name = items.getJSONObject(i).optString("name");
            ownsJava |= "product_minecraft".equals(name) || "game_minecraft".equals(name);
        }
        if (!ownsJava) throw new Failure("未验证到 Minecraft Java 版资格");
        JSONObject profile = get("Minecraft 角色", "/minecraft/profile", token);
        String id = profile.getString("id"), name = profile.getString("name");
        if (!id.matches("[a-fA-F0-9]{32}") || !name.matches("[A-Za-z0-9_]{1,16}")) {
            throw new Failure("Minecraft 角色资料无效");
        }
        String xid = xsts.getJSONObject("DisplayClaims").getJSONArray("xui").getJSONObject(0).optString("xid");
        return new Session(name, id, token, xid.matches("[0-9]{1,24}") ? xid : "", clientId, expiresAt);
    }

    private static String userHash(JSONObject token) throws Exception {
        return token.getJSONObject("DisplayClaims").getJSONArray("xui").getJSONObject(0).getString("uhs");
    }

    private static JSONObject get(String stage, String endpoint, String token) throws Exception {
        return checked(stage, LauncherHttp.request(Uri.parse(MC + endpoint), null, null, token));
    }

    private static JSONObject post(String stage, String endpoint, JSONObject data) throws Exception {
        return checked(stage, LauncherHttp.request(Uri.parse(endpoint), "application/json", data.toString(), null));
    }

    private static JSONObject checked(String stage, LauncherHttp.Response response) throws Exception {
        if (response.status != 200) throw failure(stage, response);
        return new JSONObject(response.body);
    }

    private static Failure failure(String stage, LauncherHttp.Response response) {
        long xerr = 0;
        try { xerr = new JSONObject(response.body).optLong("XErr"); }
        catch (org.json.JSONException ignored) {}
        if ("Xbox 游戏授权".equals(stage) && response.status == 401) {
            String action = "";
            if (xerr == 2148916233L) action = "。请用同一微软账号在 Xbox 官网完成玩家档案设置，然后回到 Cheems 登录。";
            if (xerr == 2148916238L) action = "。请让家庭组织者在微软家庭设置中检查此账号的 Xbox 使用权限，然后重新登录。";
            return new Failure("微软登录成功，Xbox 游戏授权未通过（HTTP 401"
                    + (xerr > 0 ? "，XErr " + xerr : "") + "）" + action);
        }
        return new Failure(stage + "失败（HTTP " + response.status + (xerr > 0 ? "，XErr " + xerr : "") + "）");
    }
}
