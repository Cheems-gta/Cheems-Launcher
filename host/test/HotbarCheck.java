package win.cheems.independent;
import java.nio.file.Files;
public final class HotbarCheck {
    public static void main(String[] ignored) throws Exception {
        var file=Files.createTempFile("cheems-hotbar",".txt");
        var bar=Hotbar.read(file.toFile());
        for(int i=0;i<9;i++) assert bar.key(1280,720,1280,720,400+i*60,686)==49+i;
        assert bar.key(1280,720,1280,720,640,652)==-1;
        assert bar.key(1280,720,1280,720,932,698)==-1;
        assert bar.key(854,480,1280,720,880,690)==57;
        assert bar.key(2400,1080,2400,1080,1200,1030)==53;
        assert bar.key(1024,768,1024,768,273,726)==49;
        Files.writeString(file,"guiScale:2\nkey_key.hotbar.5:key.keyboard.g\n");
        bar=Hotbar.read(file.toFile());
        assert bar.key(1280,720,1280,720,640,702)==71;
        assert bar.key(1280,720,1280,720,400,702)==-1;
        Files.delete(file);
    }
}
