package win.cheems.bootstrap;

import java.nio.file.Path;

public final class ResolverTest {
    public static void main(String[] args) throws Exception {
        Path dir=Path.of(args[0]), input=Path.of(args[1]);
        System.out.println(AndroidEntry.resolve(dir,input,"1.21.1",args[2]));
        for(String sized:new String[]{"0","1"}) {
            String[] fixture={"--accessToken","session-placeholder","LabUser","0123456789abcdef0123456789abcdef",
                    "1.21.1","/test/game root","/test/assets","release","legacy","client","1234",
                    "1280","720",sized,"--demo","--disableMultiplayer","--disableChat"};
            var actual=java.util.Arrays.asList(AndroidEntry.plan(dir,input,"1.21.1",args[2],fixture));
            for(String flag:new String[]{"--accessToken","--demo","--disableMultiplayer","--disableChat","--gameDir"})
                if(java.util.Collections.frequency(actual,flag)!=1) throw new AssertionError(flag);
            if(!actual.get(actual.indexOf("--accessToken")+1).equals(fixture[1])
                    || !actual.get(actual.indexOf("--gameDir")+1).equals(fixture[5])
                    || !actual.get(actual.indexOf("--assetIndex")+1).equals("17")
                    || actual.contains("--width")!=sized.equals("1")
                    || actual.contains("--quickPlayPath")) throw new AssertionError("Game bindings");
        }
        try {
            AndroidEntry.resolve(dir,input,"1.21.1","wrong.Target");
            throw new AssertionError("Incorrect main class accepted");
        } catch (IllegalStateException mismatch) {
            if (!mismatch.getMessage().contains("disagrees")) throw mismatch;
            System.out.println("Rejected incorrect main class");
        }
    }
}
