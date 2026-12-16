package win.cheems.independent;

import java.io.*;
import java.nio.file.*;
import java.util.*;
import java.util.zip.*;

/** Extract only into a fresh private staging directory. Never restore link metadata. */
final class DocumentArchive {
    static File unpack(File root,String path,boolean world) throws IOException {
        File cache = new File(root.getCanonicalFile(),"mod-cache");
        File source = new File(path).getCanonicalFile();
        if (!cache.equals(cache.getCanonicalFile()) || !source.getPath().startsWith(cache+"/") ||
                !source.isFile() || source.length()>268435456L) throw new IOException("压缩包路径或大小无效");
        Path stage=Files.createTempDirectory(cache.toPath(),".unpack-");
        boolean ok=false;
        try {
            try (ZipFile zip=new ZipFile(source)) {
                if (zip.size()>30000) throw new IOException("压缩包文件过多");
                String base="";
                if (world) {
                    int worlds=0;
                    var entries=zip.entries();
                    while(entries.hasMoreElements()) {
                        String name=entries.nextElement().getName();
                        if(name.equals("level.dat") || name.endsWith("/level.dat")) {
                            base=name.substring(0,name.length()-9);
                            worlds++;
                        }
                    }
                    if(worlds!=1) throw new IOException("请选择只含一个 Java 版世界的 ZIP，需含 level.dat");
                } else if(zip.getEntry("modrinth.index.json")==null) {
                    throw new IOException("缺少 Modrinth 整合包清单，请选择 .mrpack");
                }
                byte[] buffer=new byte[65536];
                long remaining=1024L*1024*1024;
                var entries=zip.entries();
                while(entries.hasMoreElements()) {
                    ZipEntry entry=entries.nextElement();
                    String name=entry.getName();
                    if(entry.isDirectory() || !name.startsWith(base)) continue;
                    name=name.substring(base.length());
                    if (!world && !name.equals("modrinth.index.json") &&
                            !name.startsWith("overrides/") && !name.startsWith("client-overrides/")) continue;
                    if (name.length()>512 || name.contains("\\") || name.contains(":") ||
                            name.split("/",-1).length>32) throw new IOException("压缩包路径无效");
                    for(String part:name.split("/",-1))
                        if(part.isEmpty() || part.equals(".") || part.equals("..")) throw new IOException("压缩包路径越界");
                    if (world && name.equals("session.lock")) continue;
                    Path file=stage.resolve(name);
                    if (!file.startsWith(stage)) throw new IOException("压缩包路径越界");
                    Files.createDirectories(file.getParent());
                    long limit=name.equals("modrinth.index.json")?4194304L:268435456L;
                    CRC32 crc=new CRC32();
                    try (InputStream in=zip.getInputStream(entry);
                         OutputStream out=Files.newOutputStream(file,StandardOpenOption.CREATE_NEW)) {
                        for(int n;(n=in.read(buffer))!=-1;) {
                            if((remaining-=n)<0 || (limit-=n)<0) throw new IOException("解压后文件过大");
                            crc.update(buffer,0,n);
                            out.write(buffer,0,n);
                        }
                    }
                    if(crc.getValue()!=entry.getCrc()) throw new IOException("压缩包内容校验失败");
                }
                if(world) try(InputStream in=new GZIPInputStream(Files.newInputStream(stage.resolve("level.dat")))) {
                    if(in.read()!=10) throw new IOException("世界 level.dat 无效");
                }
            }
            ok=true;
            return stage.toFile();
        } finally {
            if (!ok) clear(stage.toFile());
        }
    }
    private static void clear(File item) {
        File[] entries=item.listFiles();
        if(entries!=null) for(File child:entries) clear(child);
        item.delete();
    }
}
