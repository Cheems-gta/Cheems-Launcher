package win.cheems.bootstrap;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import org.objectweb.asm.*;

/** Java 21 hierarchy metadata adapter for cpw's ModLauncher 2–5.
 * Its read-only hierarchy visitor requests ASM5 or ASM7, rejecting nestmates or sealed classes.
 * Only adjust the visitor API for the verified class in memory, never the JAR.
 */
final class ForgeVisitor extends ClassVisitor {
    private static final String INPUT="a792d3f5e55910b2227083621da9b0019b9e2c81dde478e43d6be9629ef26622";
    private static final String V5="0a037dd8d82ad9f639b0c0a66b6dd2282f61a54c1da2b6d05e0e183d6e090277";
    private final int expectedApi;
    private int changes;

    private ForgeVisitor(ClassWriter writer,int expectedApi) {
        super(Opcodes.ASM9,writer);
        this.expectedApi=expectedApi;
    }

    static byte[] forJava21(byte[] source) throws IOException {
        final int api;
        try {
            api=switch (HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(source))) {
                case INPUT -> Opcodes.ASM5;
                case V5 -> Opcodes.ASM7;
                default -> throw new IOException("Unrecognized ModLauncher hierarchy visitor");
            };
        } catch (NoSuchAlgorithmException impossible) { throw new AssertionError(impossible); }
        ClassReader reader=new ClassReader(source);
        ClassWriter writer=new ClassWriter(reader,0);
        ForgeVisitor visitor=new ForgeVisitor(writer,api);
        reader.accept(visitor,0);
        if (visitor.changes!=1) throw new IOException("Unexpected ModLauncher hierarchy constructor");
        return writer.toByteArray();
    }

    @Override public MethodVisitor visitMethod(int access,String name,String desc,String sig,String[] exceptions) {
        MethodVisitor original=super.visitMethod(access,name,desc,sig,exceptions);
        if (!name.equals("<init>")) return original;
        return new MethodVisitor(Opcodes.ASM9,original) {
            @Override public void visitLdcInsn(Object value) {
                if (Integer.valueOf(expectedApi).equals(value)) {
                    changes++;
                    value=Opcodes.ASM9;
                }
                super.visitLdcInsn(value);
            }
        };
    }
}
