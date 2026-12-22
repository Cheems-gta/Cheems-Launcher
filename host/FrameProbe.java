package win.cheems.test;
import java.io.*;
import java.util.*;
import net.fabricmc.loader.api.entrypoint.PreLaunchEntrypoint;

public final class FrameProbe implements PreLaunchEntrypoint {
    @Override public void onPreLaunch() {
        Thread watch = new Thread(() -> {
            try (PrintWriter out = new PrintWriter(new FileWriter("frame-probe.log"))) {
                for (int i=0;i<8;i++) {
                    Thread.sleep(12000L);
                    for (Map.Entry<Thread,StackTraceElement[]> e : Thread.getAllStackTraces().entrySet()) {
                        String name=e.getKey().getName();
                        if (!name.equals("Render thread") && !name.equals("main") && !name.startsWith("Worker-Main-")) continue;
                        out.println("sample "+i+" "+name+" "+e.getKey().getState());
                        int count=0;
                        for (StackTraceElement frame:e.getValue()) {
                            out.println(frame.getClassName()+"."+frame.getMethodName()+":"+frame.getLineNumber());
                            if (++count>=16) break;
                        }
                    }
                    out.flush();
                }
            } catch (Exception e) { throw new IllegalStateException(e); }
        },"Cheems Test Frame Probe");
        watch.setDaemon(true);
        watch.start();
    }
}
