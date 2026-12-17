package win.cheems.bootstrap;

import java.io.*;
import java.net.URL;
import java.nio.file.*;
import java.util.jar.*;
import org.objectweb.asm.*;
import org.objectweb.asm.tree.*;

/** LiteLoader before 1.12 binds to a Log4j beta. Keep Minecraft's current
 * logger, map the old API calls, and skip only the duplicate file appender.
 * LaunchWrapper and its parent both load these classes, so both must see
 * the same two adapted definitions. Never modify the verified download.
 */
final class LiteLogging {
    static URL[] prepare(URL[] urls) throws IOException {
        for (URL url : urls) {
            if (!url.getPath().matches(".*/liteloader-1[.](8|9|10|11)([.][0-9]+)?(-SNAPSHOT)?[.]jar")) continue;
            Path dir = Paths.get(System.getProperty("java.io.tmpdir"));
            Path temp = Files.createTempFile(dir, "lite-logging-", ".jar");
            try {
                try (JarInputStream in = new JarInputStream(url.openStream());
                     JarOutputStream out = new JarOutputStream(Files.newOutputStream(temp))) {
                    JarEntry entry;
                    int count=0;
                    while ((entry=in.getNextJarEntry())!=null) {
                        String name=entry.getName();
                        if (!name.equals("com/mumfrey/liteloader/util/log/LiteLoaderLogger.class") &&
                            !name.equals("com/mumfrey/liteloader/core/LiteLoaderBootstrap.class")) continue;
                        ClassNode node=new ClassNode();
                        new ClassReader(in).accept(node,0);
                        for (Object item : node.methods) {
                            MethodNode method=(MethodNode)item;
                            if (method.name.equals("prepareLogger") && method.desc.equals("()V")) {
                                method.instructions.clear();
                                method.localVariables=null;
                                method.tryCatchBlocks.clear();
                                method.instructions.add(new InsnNode(Opcodes.RETURN));
                                continue;
                            }
                            for (AbstractInsnNode instruction:method.instructions.toArray()) {
                                if (!(instruction instanceof MethodInsnNode)) continue;
                                MethodInsnNode call=(MethodInsnNode)instruction;
                                if (call.owner.equals("org/apache/logging/log4j/core/LogEvent") && call.name.equals("getMillis"))
                                    call.name="getTimeMillis";
                                if (call.owner.equals("org/apache/logging/log4j/core/helpers/Booleans"))
                                    call.owner="org/apache/logging/log4j/core/util/Booleans";
                            }
                        }
                        ClassWriter writer=new ClassWriter(0);
                        node.accept(writer);
                        out.putNextEntry(new JarEntry(name));
                        out.write(writer.toByteArray());
                        out.closeEntry();
                        count++;
                    }
                    if(count!=2) throw new IOException("Missing legacy LiteLoader logger");
                }
                Path result=dir.resolve("cheems-lite-logging.jar");
                Files.move(temp,result,StandardCopyOption.REPLACE_EXISTING);
                URL[] patched=new URL[urls.length+1];
                patched[0]=result.toUri().toURL();
                System.arraycopy(urls,0,patched,1,urls.length);
                return patched;
            } finally {
                Files.deleteIfExists(temp);
            }
        }
        return urls;
    }
}
