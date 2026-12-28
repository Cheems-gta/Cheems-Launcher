package win.cheems.bootstrap;

import java.io.IOException;
import java.util.jar.JarFile;
import org.objectweb.asm.*;

/** Check the constructor constant and ensure an unknown input is rejected. */
public final class ForgeVisitorProbe {
    public static void main(String[] args) throws Exception {
        for (String path:args) try (var jar=new JarFile(path)) {
            var entry=jar.getJarEntry("cpw/mods/modlauncher/TransformerClassWriter$SuperCollectingVisitor.class");
            byte[] input=jar.getInputStream(entry).readAllBytes();
            var reader=new ClassReader(ForgeVisitor.forJava21(input));
            int[] count={0};
            reader.accept(new ClassVisitor(Opcodes.ASM9) {
                @Override public MethodVisitor visitMethod(int a,String n,String d,String s,String[] e) {
                    if (!n.equals("<init>")) return null;
                    return new MethodVisitor(Opcodes.ASM9) {
                        @Override public void visitLdcInsn(Object v) {
                            if (Integer.valueOf(Opcodes.ASM9).equals(v)) count[0]++;
                        }
                    };
                }
            },0);
            if (count[0]!=1) throw new AssertionError();
            input[0]^=1;
            try {
                ForgeVisitor.forJava21(input);
                throw new AssertionError("Expected rejection");
            } catch (IOException expected) {
                System.out.println("PASS "+path);
            }
        }
    }
}
