        // Upstream HMCLCore requires Java 21. Keep older Java installations on
        // the Android port. Never put its JavaFX/Gson dependencies on the game CP.
        boolean upstream = javaVersion.getVersion() >= 21;
        boolean planGame = upstream && !version.getMinecraftArguments().isPresent()
                && version.getArguments().isPresent()
                && ("net.minecraft.client.main.Main".equals(version.getMainClass())
                    || "net.fabricmc.loader.impl.launch.knot.KnotClient".equals(version.getMainClass()));
        if (upstream) {
            if (planGame) res.add("-Dcheems.hmcl.arguments=true");
            File root = win.cheems.independent.HmclRuntime.prepare(context);
            File manifest = File.createTempFile("resolved-", ".json", root);
            com.google.gson.JsonObject resolved = com.tungsten.fclcore.util.gson.JsonUtils.GSON
                    .toJsonTree(version).getAsJsonObject();
            // FCL already merged these into the launch version. Do not apply twice.
            if (!version.isResolved()) throw new IOException("Unresolved Android game version");
            resolved.remove("patches");
            resolved.remove("inheritsFrom");
            resolved.addProperty("root", false);
            java.nio.file.Files.write(manifest.toPath(), resolved.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8));
            res.add("-Dcheems.hmcl.manifest="+manifest.getAbsolutePath());
            res.add("-Dcheems.hmcl.runtime="+new File(root,"runtime").getAbsolutePath());
            res.add("-Dcheems.hmcl.expected="+version.getMainClass());
            res.add("-Dcheems.hmcl.game="+repository.getGameVersion(version).orElse(version.getId()));
            classpath.add(new File(root,"bootstrap.jar").getAbsolutePath());
        }
