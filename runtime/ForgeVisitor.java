package win.cheems.bootstrap;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import org.objectweb.asm.*;

/** Java 21 hierarchy metadata adapter for cpw's ModLauncher 2–4 (same class digest).
 * Its read-only hierarchy visitor requests ASM5, which rejects nestmates.
 * Only adjust the visitor API for the verified class in memory, never the JAR.
 */
final class ForgeVisitor extends ClassVisitor {
    private static final String INPUT="a792d3f5e55910b2227083621da9b0019b9e2c81dde478e43d6be9629ef26622";
    private int changes;

    private ForgeVisitor(ClassWriter writer) { super(Opcodes.ASM9,writer); }

    static byte[] forJava21(byte[] source) throws IOException {
        try {
            if (!INPUT.equals(HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(source))))
                throw new IOException("Unrecognized ModLauncher hierarchy visitor");
        } catch (NoSuchAlgorithmException impossible) { throw new AssertionError(impossible); }
        ClassReader reader=new ClassReader(source);
        ClassWriter writer=new ClassWriter(reader,0);
        ForgeVisitor visitor=new ForgeVisitor(writer);
        reader.accept(visitor,0);
        if (visitor.changes!=1) throw new IOException("Unexpected ModLauncher hierarchy constructor");
        return writer.toByteArray();
    }

    @Override public MethodVisitor visitMethod(int access,String name,String desc,String sig,String[] exceptions) {
        MethodVisitor original=super.visitMethod(access,name,desc,sig,exceptions);
        if (!name.equals("<init>")) return original;
        return new MethodVisitor(Opcodes.ASM9,original) {
            @Override public void visitLdcInsn(Object value) {
                if (Integer.valueOf(Opcodes.ASM5).equals(value)) {
                    changes++;
                    value=Opcodes.ASM9;
                }
                super.visitLdcInsn(value);
            }
        };
    }
}
