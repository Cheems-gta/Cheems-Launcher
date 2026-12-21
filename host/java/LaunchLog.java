package win.cheems.independent;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.regex.Pattern;

/** Never put raw log text, exception messages or arbitrary class names on the clipboard. */
final class LaunchLog {
    private static final Pattern EXCEPTION = Pattern.compile(
        "(?m)^(?:[ \\t]*(?:Caused by: |Exception in thread \"[^\"\\r\\n]+\" )?|[^\\r\\n]{0,160}\\b(?:FATAL|ERROR)\\b[^\\r\\n]{0,64}?: )" +
        "(?:[a-zA-Z0-9_$]+\\.){0,12}(NoClassDefFoundError|ClassNotFoundException|NoSuchMethodError|" +
        "NoSuchFieldError|IllegalAccessError|InaccessibleObjectException|ExceptionInInitializerError|" +
        "IllegalArgumentException|IllegalStateException|NullPointerException|ClassCastException|" +
        "UnsupportedClassVersionError|UnsatisfiedLinkError|OutOfMemoryError|StackOverflowError|" +
        "LWJGLException|OpenGLException|MissingModsException|LoaderExceptionModCrash|LoaderException|" +
        "DuplicateModsFoundException|MixinApplyError|MixinTransformerError|VerifyError|ZipException|" +
        "FileNotFoundException|IOException|RuntimeException)(?=[:\\s]|$)");
    private static final int LIMIT = 96 * 1024;
    private static boolean recent(File root, String name, long start) throws IOException {
        File file = new File(root,name);
        return file.getCanonicalFile().equals(file) && file.isFile() &&
            file.lastModified() >= start && file.lastModified() <= System.currentTimeMillis()+2000L;
    }
    private static String read(File file, boolean head) throws IOException {
        try (RandomAccessFile stream = new RandomAccessFile(file,"r")) {
            long length = stream.length();
            byte[] data = new byte[(int)Math.min(length,LIMIT)];
            if (!head) stream.seek(length-data.length);
            stream.readFully(data);
            return new String(data, StandardCharsets.UTF_8);
        }
    }
    static String hint(File instance, long start) {
        if (start<=0) return "";
        String fallback="";
        try {
            File root=instance.getCanonicalFile();
            File dir=new File(root,"crash-reports");
            File[] files=dir.getCanonicalFile().equals(dir) ?
                dir.listFiles((d,n)->n.startsWith("crash-") && n.endsWith(".txt")) : null;
            File newest=null;
            if (files!=null) for (File f: files)
                if (recent(root,"crash-reports/"+f.getName(),start) &&
                    (newest==null || f.lastModified()>newest.lastModified())) newest=f;
            String[] logs={newest==null ? null : "crash-reports/"+newest.getName(),
                "logs/latest.log","logs/debug.log","logs/fml-client-latest.log"};
            for (String name:logs) {
                if (name==null) continue;
                try {
                    if (!recent(root,name,start)) continue;
                    boolean crash=name.startsWith("crash-reports/");
                    String log=read(new File(root,name), crash);
                    GameCrashAnalysis known=GameCrashAnalysis.fromLog(log);
                    var matcher=EXCEPTION.matcher(log);
                    String type="";
                    while (matcher.find()) type=matcher.group(1);
                    String detail=type.isEmpty() ? "" : "\n异常类型 · "+type;
                    String source="\n日志来源 · "+(crash ? "本次崩溃报告" : name);
                    if (known!=null) return known.report()+detail+source;
                    if (!detail.isEmpty() && fallback.isEmpty()) fallback=detail+source;
                } catch (IOException | SecurityException ignored) { /* rotated */ }
            }
        } catch (IOException | SecurityException ignored) { /* unavailable */ }
        return fallback;
    }
}
