package win.cheems.bootstrap;

import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.*;

/** Only this tiny bootstrap is on the game's classpath. Never pass session data into resolution. */
public final class AndroidEntry {
    static String resolve(Path dir, Path manifest, String game, String expected) throws Exception {
        return plan(dir,manifest,game,expected,null)[0];
    }

    // Fixed protocol between the Android port and the isolated upstream loader.
    // No access token in a JVM property, manifest, or upstream parser.
    static final String[] FIELDS = {"auth_player_name", "auth_uuid", "version_name",
            "game_directory", "assets_root", "assets_index_name", "version_type",
            "user_type", "clientid", "auth_xuid", "resolution_width", "resolution_height"};
    static String[] plan(Path dir, Path manifest, String game, String expected, String[] args) throws Exception {
        URL[] urls;
        try (var entries=Files.list(dir)) {
            var jars=entries.filter(p->p.getFileName().toString().endsWith(".jar")).sorted().toList();
            urls=new URL[jars.size()];
            for (int i=0;i<urls.length;i++) urls[i]=jars.get(i).toUri().toURL();
        }
        try (var isolated=new URLClassLoader(urls,ClassLoader.getPlatformClassLoader())) {
            var resolver=isolated.loadClass("win.cheems.core.AndroidResolver");
            Map<String,String> bindings=null;
            int tail=FIELDS.length+3;
            if (args!=null) {
                if (args.length<tail || !"--accessToken".equals(args[0]) || args[1].isBlank())
                    throw new IllegalStateException("Malformed Android session inputs");
                bindings=new HashMap<>();
                for(int i=0;i<FIELDS.length;i++) bindings.put("${"+FIELDS[i]+"}",args[i+2]);
                bindings.put("${auth_access_token}", "__CHEEMS_SESSION__");
            }
            var command=(String[])resolver.getMethod("plan",String.class,String.class,Map.class,boolean.class)
                    .invoke(null,manifest.toString(),game,bindings,args!=null && "1".equals(args[tail-1]));
            if (!expected.equals(command[0])) throw new IllegalStateException("HMCLCore entry disagrees with Android");
            if (args==null) return command;
            int tokens=0;
            for (int i=1;i<command.length;i++) {
                if ("--accessToken".equals(command[i])) {
                    if (++tokens!=1 || i+1>=command.length || !"__CHEEMS_SESSION__".equals(command[i+1]))
                        throw new IllegalStateException("Invalid session binding");
                    command[++i]=args[1];
                } else if (command[i].contains("${") || command[i].contains("__CHEEMS_SESSION__")) {
                    throw new IllegalStateException("Unsupported manifest argument at index "+i);
                }
            }
            if(tokens!=1) throw new IllegalStateException("No game session binding");
            var result=Arrays.copyOf(command,command.length+args.length-tail);
            System.arraycopy(args,tail,result,command.length,args.length-tail);
            System.out.println("CheemsHMCL upstream game arguments="+(command.length-1));
            return result;
        }
    }
    public static void main(String[] args) throws Throwable {
        var manifest=Path.of(System.getProperty("cheems.hmcl.manifest"));
        String[] command;
        boolean upstreamArgs=Boolean.getBoolean("cheems.hmcl.arguments");
        try {
            command=plan(Path.of(System.getProperty("cheems.hmcl.runtime")),manifest,
                    System.getProperty("cheems.hmcl.game"),System.getProperty("cheems.hmcl.expected"),upstreamArgs?args:null);
        } finally {
            Files.deleteIfExists(manifest);
        }
        try {
            ClassLoader.getSystemClassLoader().loadClass(command[0]).getMethod("main",String[].class)
                    .invoke(null,(Object)(upstreamArgs?Arrays.copyOfRange(command,1,command.length):args));
        } catch (java.lang.reflect.InvocationTargetException e) {
            throw e.getCause();
        }
    }
}
