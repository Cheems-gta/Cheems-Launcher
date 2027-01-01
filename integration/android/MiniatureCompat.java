package win.cheems.independent;

import java.io.*;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.zip.*;

/** Build a separate, selectable MIT Miniature variant. Never edit an original or change Iris preferences. */
final class MiniatureCompat {
    static final String SOURCE="miniature-shader-2.19.zip";
    static final String OUTPUT="miniature-shader-2.19-cheems.zip";
    private static final String PIN="bc2d9f3d135e8608f4735e5372b893e17cdc630b7536ec1e0b9a4d2734167d1a2102e60de60731d21d8a9741cec1a82530d03bf634b7e7cf9a0f107077c0e7fa";
    private static String single(String source, String before, String after) throws IOException {
        if (source.indexOf(before)<0 || source.indexOf(before)!=source.lastIndexOf(before))
            throw new IOException("Unexpected shader source");
        return source.replace(before,after);
    }
    static void prepare(File instance) throws IOException {
        if (!instance.getName().equals("1.21.1-fabric")) return;
        Path root=instance.toPath().resolve("shaderpacks");
        if(!Files.isDirectory(root,LinkOption.NOFOLLOW_LINKS)) return;
        Path src=root.resolve(SOURCE), dest=root.resolve(OUTPUT);
        if (Files.exists(dest,LinkOption.NOFOLLOW_LINKS) || !Files.isRegularFile(src,LinkOption.NOFOLLOW_LINKS)
                || Files.size(src)!=43913) return;
        byte[] original=Files.readAllBytes(src);
        try {
            var hash=MessageDigest.getInstance("SHA-512").digest(original);
            if (!new java.math.BigInteger(1,hash).toString(16).equals(PIN)) return;
        } catch(java.security.NoSuchAlgorithmException e){ throw new IOException(e); }
        Path work=Files.createTempFile(root,"miniature-",".tmp");
        int changed=0;
        try {
            try(var in=new ZipInputStream(new ByteArrayInputStream(original));
                var out=new ZipOutputStream(Files.newOutputStream(work))) {
                for(ZipEntry item;(item=in.getNextEntry())!=null;) {
                    String name=item.getName();
                    out.putNextEntry(new ZipEntry(name));
                    ByteArrayOutputStream content=new ByteArrayOutputStream();
                    byte[] buf=new byte[8192];
                    for(int n;(n=in.read(buf))>0;) content.write(buf,0,n);
                    byte[] data=content.toByteArray();
                    // Pass the already computed interpolant explicitly, preserving
                    // fog and diffuse lighting while avoiding a global varying read.
                    if(name.equals("shaders/common/getDiffuse.vsh")) {
                        String text=single(new String(data,StandardCharsets.UTF_8),"bool isThin) {","bool isThin, float fogAmount) {");
                        data=single(text,"(1.0 - fogMix)","(1.0 - fogAmount)").getBytes(StandardCharsets.UTF_8);
                        changed++;
                    } else if(name.equals("shaders/program/textured_lit.vsh")) {
                        data=single(new String(data,StandardCharsets.UTF_8),"getDiffuse(sunHeight, skyLight, isThin);",
                                "getDiffuse(sunHeight, skyLight, isThin, fogMix);").getBytes(StandardCharsets.UTF_8);
                        changed++;
                    }
                    out.write(data);
                    out.closeEntry();
                }
                if (changed!=2) throw new IOException("Incomplete Miniature variant");
                out.putNextEntry(new ZipEntry("Miniature-LICENSE.txt"));
                out.write(LICENSE.getBytes(StandardCharsets.UTF_8));
                out.closeEntry();
            }
            Files.move(work,dest);
        } finally { Files.deleteIfExists(work); }
    }
    private static final String LICENSE = "MIT License\n\nCopyright (c) 2022 Mateus A. Kreuch\n\nPermission is hereby granted, free of charge, to any person obtaining a copy\nof this software and associated documentation files (the \"Software\"), to deal\nin the Software without restriction, including without limitation the rights\nto use, copy, modify, merge, publish, distribute, sublicense, and/or sell\ncopies of the Software, and to permit persons to whom the Software is\nfurnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all\ncopies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR\nIMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,\nFITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE\nAUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER\nLIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,\nOUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE\nSOFTWARE.\n";
}
