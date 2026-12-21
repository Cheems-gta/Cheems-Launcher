package win.cheems.independent;
import java.nio.file.*;

public class LaunchLogCheck {
    public static void main(String[] args) throws Exception {
        var folder=Files.createTempDirectory("cheems-log");
        var logs=Files.createDirectories(folder.resolve("logs"));
        var latest=logs.resolve("latest.log");
        var debug=logs.resolve("debug.log");
        var reports=Files.createDirectories(folder.resolve("crash-reports"));
        var crash=reports.resolve("crash-client.txt");
        long time=System.currentTimeMillis()-1000;
        try {
            Files.writeString(latest,"no exception");
            Files.writeString(debug,"java.lang.RuntimeException: token=abc\nCaused by: java.lang.NoClassDefFoundError: private.name");
            String report=LaunchLog.hint(folder.toFile(), time);
            assert report.contains("NoClassDefFoundError") && report.contains("debug.log");
            assert !report.contains("token") && !report.contains("private");
            assert LaunchLog.hint(folder.toFile(),time+60000).isEmpty();
            Files.writeString(crash,"net.minecraftforge.fml.common.MissingModsException: private");
            assert LaunchLog.hint(folder.toFile(),time).contains("模组缺少依赖");
            Files.writeString(crash,"net.minecraftforge.fml.common.DuplicateModsFoundException: private");
            assert LaunchLog.hint(folder.toFile(),time).contains("重复模组");
            Files.delete(crash);
            Files.delete(debug);
            Files.writeString(latest,"demo.secret.CustomException: password\nINFO java.lang.NullPointerException");
            assert LaunchLog.hint(folder.toFile(),time).isEmpty();
            Files.writeString(latest,"java.lang.NullPointerException: secret");
            Files.createSymbolicLink(crash,latest);
            assert !LaunchLog.hint(folder.toFile(),time).contains("崩溃报告");
        } finally {
            for (var file:new Path[]{crash,latest,debug,reports,logs,folder}) Files.deleteIfExists(file);
        }
    }
}
