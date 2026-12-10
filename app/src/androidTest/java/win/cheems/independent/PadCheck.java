package win.cheems.independent;

import android.app.Instrumentation;
import android.content.Intent;
import android.os.Bundle;
import android.os.SystemClock;
import android.view.MotionEvent;
import android.view.ViewGroup;

public final class PadCheck extends Instrumentation {
    private boolean runJavaProbe, runClientCheck;
    private static native int probeClientEntry(String path, android.view.Surface surface,
                                                String classpath, String[] arguments, String logOption);
    private static native int probeJava(String path, android.view.Surface surface);

    @Override public void onCreate(Bundle args) {
        super.onCreate(args);
        runJavaProbe = args != null && "true".equals(args.getString("java-probe"));
        runClientCheck = args != null && "true".equals(args.getString("client-check"));
        start();
    }

    private static void send(TouchActivity.Pad pad, int action, int... ids) {
        MotionEvent.PointerProperties[] props = new MotionEvent.PointerProperties[ids.length];
        MotionEvent.PointerCoords[] coords = new MotionEvent.PointerCoords[ids.length];
        for (int i = 0; i < ids.length; i++) {
            props[i] = new MotionEvent.PointerProperties();
            props[i].id = ids[i];
            props[i].toolType = MotionEvent.TOOL_TYPE_FINGER;
            coords[i] = new MotionEvent.PointerCoords();
            if (ids[i] == 4) {
                coords[i].x = pad.stickX() + pad.radius() * .7f;
                coords[i].y = pad.baseY();
            } else if (ids[i] == 5) {
                coords[i].x = pad.getWidth() * (action == MotionEvent.ACTION_MOVE ? .72f : .65f);
                coords[i].y = pad.getHeight() * (action == MotionEvent.ACTION_MOVE ? .36f : .30f);
            } else {
                int key = ids[i] == 7 ? 6 : ids[i] == 9 ? 7 : ids[i] - 10;
                coords[i].x = pad.bounds(key).centerX();
                coords[i].y = pad.bounds(key).centerY();
            }
        }
        long now = SystemClock.uptimeMillis();
        MotionEvent e = MotionEvent.obtain(now, now, action, ids.length, props, coords,
                0, 0, 1, 1, 0, 0, android.view.InputDevice.SOURCE_TOUCHSCREEN, 0);
        try { pad.dispatchTouchEvent(e); } finally { e.recycle(); }
    }

    private static float movementStep(TouchActivity.Pad pad) {
        float before = pad.scene.x;
        pad.advanceMovement(.1f);
        return pad.scene.x - before;
    }

    private static void checkWalking(TouchActivity.Pad pad, float walking) {
        if (Math.abs(movementStep(pad) - walking) > .0001f) {
            throw new AssertionError("continue walking at normal speed after releasing sprint");
        }
    }

    private void checkModFiles() throws Exception {
        java.io.File directory = ModFiles.directory(getTargetContext().getCacheDir(), "fabric");
        java.io.ByteArrayOutputStream bytes = new java.io.ByteArrayOutputStream();
        try (java.util.zip.ZipOutputStream jar = new java.util.zip.ZipOutputStream(bytes)) {
            jar.putNextEntry(new java.util.zip.ZipEntry("fabric.mod.json"));
            jar.write("{}".getBytes(java.nio.charset.StandardCharsets.UTF_8));
            jar.closeEntry();
        }
        byte[] jar = bytes.toByteArray();
        ModFiles.importJar(new java.io.ByteArrayInputStream(jar), directory, "test-mod.jar", "fabric");
        java.io.File installed = new java.io.File(directory, "test-mod.jar");
        if (installed.length() != jar.length) throw new AssertionError("import did not write JAR");
        try {
            ModFiles.importJar(new java.io.ByteArrayInputStream(jar), directory, "test-mod.jar", "fabric");
            throw new AssertionError("duplicate import overwrote installed JAR");
        } catch (java.nio.file.FileAlreadyExistsException expected) {
            // Existing copy must remain available until the user removes it.
        }
        try {
            ModFiles.importJar(new java.io.ByteArrayInputStream(jar), directory, "wrong-loader.jar", "forge");
            throw new AssertionError("incompatible loader accepted");
        } catch (java.io.IOException expected) {
            if (new java.io.File(directory, "wrong-loader.jar").exists()) throw expected;
        }
        ModFiles.remove(installed);
        java.io.File archive = new java.io.File(directory.getParentFile(), "removed-mods");
        if (installed.exists() || archive.listFiles(file -> file.length() == jar.length).length != 1) {
            throw new AssertionError("removed JAR was not archived");
        }
    }

    private void checkLaunchArguments() throws Exception {
        java.io.File root = getTargetContext().getCacheDir();
        java.io.File client = java.io.File.createTempFile("launch-client", ".jar", root);
        try {
            org.json.JSONObject metadata = new org.json.JSONObject(
                    "{\"id\":\"1.21.1\",\"type\":\"release\",\"mainClass\":\"net.minecraft.client.main.Main\","
                    + "\"javaVersion\":{\"majorVersion\":21},\"assetIndex\":{\"id\":\"17\"},"
                    + "\"arguments\":{\"game\":[\"--username\",\"${auth_player_name}\","
                    + "\"--accessToken\",\"${auth_access_token}\",\"--gameDir\",\"${game_directory}\","
                    + "{\"value\":\"--demo\"}]}}");
            VanillaLaunch.Installation files = new VanillaLaunch.Installation(root, metadata,
                    java.util.Collections.singletonList(client));
            MicrosoftLogin.Session profile = new MicrosoftLogin.Session("TestPlayer", "id", "fixture-token",
                    "", "public-fixture-id", SystemClock.elapsedRealtime() + 10000);
            VanillaLaunch.Plan plan = VanillaLaunch.prepare(files, profile);
            if (!java.util.Arrays.equals(plan.gameArguments, new String[] {
                    "--username", "TestPlayer", "--accessToken", "fixture-token",
                    "--gameDir", root.getCanonicalPath()}) || !client.getCanonicalPath().equals(plan.classpath)) {
                throw new AssertionError("incorrect official launch argument resolution");
            }
            GameHandoff transfer = new GameHandoff(plan, profile.expiresAt);
            VanillaLaunch.Plan handedOff = GameHandoff.take(transfer);
            if (!java.util.Arrays.equals(plan.gameArguments, handedOff.gameArguments)) {
                throw new AssertionError("game process received incorrect arguments");
            }
            try {
                GameHandoff.take(transfer);
                throw new AssertionError("game session handoff was reusable");
            } catch (IllegalStateException expected) {
                // One transfer authorizes one launch.
            }
            MicrosoftLogin.Session expired = new MicrosoftLogin.Session("TestPlayer", "id", "old-token",
                    "", "public-fixture-id", 0);
            try {
                VanillaLaunch.prepare(files, expired);
                throw new AssertionError("expired session accepted");
            } catch (java.io.IOException expected) {
                // The game must never receive an expired session.
            }
        } finally {
            client.delete();
        }
    }

    private void checkOfficialMain(java.io.File root, android.view.Surface surface) throws Exception {
        java.nio.file.Path libraries = new java.io.File(root, "libraries").toPath();
        java.util.List<String> jars = new java.util.ArrayList<>();
        jars.add(new java.io.File(root, "graphics/client.jar").getPath());
        try (java.util.stream.Stream<java.nio.file.Path> files = java.nio.file.Files.walk(libraries)) {
            files.filter(path -> path.toString().endsWith(".jar")).sorted()
                    .forEach(path -> jars.add(path.toString()));
        }
        int code = probeClientEntry(root.getAbsolutePath(), surface,
                String.join(java.io.File.pathSeparator, jars), new String[0], "");
        java.nio.file.Path report = new java.io.File(root, "graphics/native-failure.txt").toPath();
        String message = new String(java.nio.file.Files.readAllBytes(report), java.nio.charset.StandardCharsets.UTF_8);
        if (code != -16 || !message.contains("MissingRequiredOptionsException")
                || !message.contains("accessToken")) {
            throw new AssertionError("Official main did not reach its argument check: " + code + " " + message);
        }
    }

    @Override public void onStart() {
        Bundle result = new Bundle();
        try {
            if (runJavaProbe || runClientCheck) {
                java.io.File directory = new java.io.File(getTargetContext().getFilesDir(), "java-probe");
                System.load(new java.io.File(directory, "libcheemsprobe.so").getAbsolutePath());
                RuntimeSurfaceActivity activity = (RuntimeSurfaceActivity) startActivitySync(
                        new Intent(getTargetContext(), RuntimeSurfaceActivity.class)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                android.view.Surface surface = activity.ready.get(15, java.util.concurrent.TimeUnit.SECONDS);
                if (!surface.isValid()) throw new AssertionError("Android surface is invalid");
                if (runClientCheck) {
                    checkOfficialMain(directory, surface);
                    runOnMainSync(activity::finish);
                    result.putString("result", "CHEEMS_CLIENT_MAIN_REACHED");
                    finish(-1, result);
                    return;
                }
                System.load(new java.io.File(directory, "graphics/libglfw.so").getAbsolutePath());
                GameControls.send(0, 341, 1, 0);
                GameControls.send(0, 341, 0, 0);
                GameControls.send(2, 0, 110, 80);
                GameControls.send(5, 0, 1, 0);
                GameControls.send(5, 0, 0, 0);
                int feature = probeJava(directory.getAbsolutePath(), surface);
                runOnMainSync(activity::finish);
                if (feature != 21) throw new AssertionError("OpenJDK probe returned " + feature);
                result.putString("result", "CHEEMS_LWJGL_MOBILEGLUES_OK");
                finish(-1, result);
                return;
            }
            checkModFiles();
            checkLaunchArguments();
            TouchActivity activity = (TouchActivity)startActivitySync(new Intent(getTargetContext(), TouchActivity.class)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
            waitForIdleSync();
            runOnMainSync(() -> {
                ViewGroup content = activity.findViewById(android.R.id.content);
                TouchActivity.Pad pad = (TouchActivity.Pad)content.getChildAt(0);
                send(pad, MotionEvent.ACTION_DOWN, 4);
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (1<<8), 4, 7);
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (2<<8), 4, 7, 9);
                if (pad.dx <= 0 || pad.jump != 7 || pad.attack != 9) throw new AssertionError("simultaneous press");
                send(pad, MotionEvent.ACTION_POINTER_UP | (1<<8), 4, 7, 9);
                if (pad.jump != -1 || pad.attack != 9 || pad.dx <= 0) throw new AssertionError("individual release");
                send(pad, MotionEvent.ACTION_CANCEL, 4, 9);
                if (pad.stick != -1 || pad.attack != -1 || pad.dx != 0) throw new AssertionError("cancel");
                send(pad, MotionEvent.ACTION_DOWN, 14);
                send(pad, MotionEvent.ACTION_UP, 14);
                if (!pad.bag) throw new AssertionError("bag key");
                send(pad, MotionEvent.ACTION_DOWN, 10);
                send(pad, MotionEvent.ACTION_UP, 10);
                if (pad.bag || activity.isFinishing()) throw new AssertionError("close bag");
                send(pad, MotionEvent.ACTION_DOWN, 13);
                send(pad, MotionEvent.ACTION_UP, 13);
                if (!pad.lit) throw new AssertionError("interact");
                send(pad, MotionEvent.ACTION_DOWN, 4);
                float walking = movementStep(pad);
                if (walking <= 0) throw new AssertionError("walk");
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (1 << 8), 4, 12);
                if (movementStep(pad) <= walking) throw new AssertionError("sprint while held");
                send(pad, MotionEvent.ACTION_POINTER_UP | (1 << 8), 4, 12);
                checkWalking(pad, walking);
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (1 << 8), 4, 12);
                send(pad, MotionEvent.ACTION_POINTER_UP | (1 << 8), 4, 12);
                checkWalking(pad, walking);
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (1 << 8), 4, 12);
                send(pad, MotionEvent.ACTION_CANCEL, 4, 12);
                if (movementStep(pad) != 0) throw new AssertionError("stop on cancel");
                send(pad, MotionEvent.ACTION_DOWN, 4);
                checkWalking(pad, walking);
                send(pad, MotionEvent.ACTION_UP, 4);
                send(pad, MotionEvent.ACTION_DOWN, 4);
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (1 << 8), 4, 5);
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (2 << 8), 4, 5, 7);
                send(pad, MotionEvent.ACTION_MOVE, 4, 5, 7);
                if (pad.scene.yaw <= 0 || pad.scene.pitch <= 0 || pad.dx <= 0 || pad.jump != 7) {
                    throw new AssertionError("look while moving and jumping");
                }
                float yaw = pad.scene.yaw;
                send(pad, MotionEvent.ACTION_POINTER_UP | (1 << 8), 4, 5, 7);
                send(pad, MotionEvent.ACTION_MOVE, 4, 7);
                if (pad.look != -1 || pad.scene.yaw != yaw || pad.dx <= 0 || pad.jump != 7) {
                    throw new AssertionError("release look independently");
                }
                send(pad, MotionEvent.ACTION_POINTER_DOWN | (2 << 8), 4, 7, 5);
                send(pad, MotionEvent.ACTION_CANCEL, 4, 7, 5);
                if (pad.look != -1 || pad.dx != 0 || pad.jump != -1) {
                    throw new AssertionError("cancel movement, look and jump");
                }
                activity.finish();
            });
            result.putString("result", "CHEEMS_PAD_OK");
            finish(-1, result);
        } catch (Throwable error) {
            result.putString("error", error.toString());
            finish(0, result);
        }
    }
}
