package win.cheems.core;

import org.jackhuang.hmcl.game.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.*;
import static org.junit.jupiter.api.Assertions.*;

/// Repository safety checks using the upstream manifest reader.
@org.jetbrains.annotations.NotNullByDefault
class CheemsCoreTest {
    /// Attempt to reinstall over an existing version, then verify the original bytes.
    @Test void readAndProtectExisting(@TempDir Path root) throws Exception {
        Path dir=Files.createDirectories(root.resolve("versions/probe"));
        Path json=dir.resolve("probe.json");
        String source="{\"id\":\"probe\",\"type\":\"release\",\"mainClass\":\"probe.Main\",\"libraries\":[]}";
        Files.writeString(json,source);
        var core=new CheemsCore(root);
        var id=new GameInstanceID("probe");
        assertEquals(root.toRealPath(),org.jackhuang.hmcl.util.CacheRepository.getInstance().getCommonDirectory());
        assertThrows(java.io.IOException.class,()->new CheemsCore(root.resolve("other")));
        assertEquals("probe.Main",core.getInstance(id).getResolvedManifest().mainClass());
        assertEquals(dir.toRealPath(),core.getInstance(id).getRunDirectory());
        assertThrows(java.io.IOException.class,()->core.install(id,"1.20.1",null,null));
        assertThrows(IllegalArgumentException.class,()->core.install(id,"1.20.1",GameComponentType.FABRIC,null));
        assertEquals(source,Files.readString(json));
    }
}
