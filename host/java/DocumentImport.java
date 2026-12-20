package win.cheems.independent;

import android.content.ContentResolver;
import android.database.Cursor;
import android.net.Uri;
import android.provider.OpenableColumns;
import java.io.*;
import java.nio.file.Files;
import java.util.Locale;

/** Read a transient SAF grant while it is valid. Keep documents off the UI thread
 * and out of platform messages, including providers which omit MIME and size. */
final class DocumentImport {
    static void discard(java.util.List<File> files) {
        for(File file:files) {
            file.delete();
            file.getParentFile().delete();
        }
    }

    static File copy(ContentResolver provider, Uri uri, File root, long remaining) throws IOException {
        if (!"content".equals(uri.getScheme())) throw new IOException("请选择系统文件管理器中的文件");
        String name = null;
        try (Cursor rows = provider.query(uri, new String[]{OpenableColumns.DISPLAY_NAME},null,null,null)) {
            if (rows != null && rows.moveToFirst()) name = rows.getString(0);
        } catch (RuntimeException unavailable) {
            // Some cloud providers supply only a document ID.
        }
        if (name == null || name.isEmpty()) {
            name = uri.getLastPathSegment();
            if (name != null) name = name.substring(name.lastIndexOf('/')+1);
        }
        if (name == null || name.length()>184 || name.matches("(?s).*[\\\\/\\p{Cntrl}].*"))
            throw new IOException("文件名无效，请重命名后再试");
        int dot = name.lastIndexOf('.');
        if (dot < 1 || !name.substring(dot).toLowerCase(Locale.ROOT).matches("[.](jar|litemod|zip|mrpack)"))
            throw new IOException("请选择 JAR、LITEMOD、MRPACK 或 ZIP 文件");
        name = name.substring(0,dot) + name.substring(dot).toLowerCase(Locale.ROOT);
        File cache = new File(root,"mod-cache");
        if (!cache.getCanonicalFile().equals(cache)) throw new IOException("缓存路径不可用");
        Files.createDirectories(cache.toPath());
        File stage=Files.createTempDirectory(cache.toPath(),".document-").toFile();
        File target=new File(stage,name);
        boolean ok=false;
        try {
            try (InputStream in=provider.openInputStream(uri); OutputStream out=new FileOutputStream(target)) {
                if (in==null) throw new IOException("无法读取选中的文件");
                byte[] block=new byte[65536];
                long total=0;
                for (int n;(n=in.read(block))!=-1;) {
                    if ((total+=n)>268435456L) throw new IOException("文件不能超过 256 MiB");
                    if (total>remaining) throw new IOException("一次导入不能超过 512 MiB，请分批选择");
                    out.write(block,0,n);
                }
                if (total==0) throw new IOException("选中的文件为空");
            }
            ok=true;
            return target;
        } finally {
            if (!ok) { target.delete(); stage.delete(); }
        }
    }
}
