package win.cheems.independent;
import java.nio.file.*;
import java.util.List;
public final class TouchOptionsCheck {
    public static void main(String[] args) throws Exception {
        for (String v : List.of("1.10", "1.12.2", "1.21.1", "1.21.11", "24w14a", "26.1"))
            assert TouchOptions.supportsJump(v) : v;
        for (String v : List.of("b1.7.3", "1.0", "1.9.4", "15w34a"))
            assert !TouchOptions.supportsJump(v) : v;
        var root=Files.createTempDirectory("touch-options");
        var file=root.resolve("options.txt");
        TouchOptions.initialize(root.toFile(),"1.8.9");
        assert !Files.exists(file);
        TouchOptions.initialize(root.toFile(),"1.21.1");
        assert Files.readString(file).equals("autoJump:true\ntoggleSprint:false\n");
        Files.writeString(file,"autoJump:false\n");
        TouchOptions.initialize(root.toFile(),"1.21.1");
        assert Files.readString(file).equals("autoJump:false\n");
        var loader=Files.createDirectory(root.resolve("1.21.1-neoforge"));
        var saved=loader.resolve("options.txt");
        Files.writeString(saved,"autoJump:false\r\nlang:zh_cn\r\ntoggleSprint:true\r\nkey_key.jump:key.keyboard.space");
        TouchOptions.initialize(loader.toFile(),"1.21.1");
        assert Files.readString(saved).equals("autoJump:true\r\nlang:zh_cn\r\ntoggleSprint:false\r\nkey_key.jump:key.keyboard.space");
        var custom=Files.createDirectory(root.resolve("custom"));
        Files.createSymbolicLink(custom.resolve("options.txt"),file);
        TouchOptions.initialize(custom.toFile(),"1.21.1");
        assert Files.readString(file).equals("autoJump:false\n");
    }
}
