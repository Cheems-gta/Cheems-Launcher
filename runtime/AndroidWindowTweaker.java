package win.cheems.bootstrap;

import net.minecraft.launchwrapper.IClassTransformer;
import net.minecraft.launchwrapper.LaunchClassLoader;
import net.minecraft.launchwrapper.VanillaTweaker;
import org.objectweb.asm.*;
import org.objectweb.asm.tree.*;

/** Keep LaunchWrapper's path handling but let LWJGL create its standalone
 * window on the Android Surface. The desktop Frame cannot run headless.
 * Only changes AWT container setup in memory; never writes a client jar.
 */
public final class AndroidWindowTweaker extends VanillaTweaker {
    @Override public void injectIntoClassLoader(LaunchClassLoader loader) {
        loader.registerTransformer(WindowAdapter.class.getName());
        super.injectIntoClassLoader(loader);
    }

    public static final class WindowAdapter implements IClassTransformer {
        private static boolean desktop(String name) {
            return name.equals("java/awt/Frame") || name.equals("java/awt/Canvas");
        }
        @Override public byte[] transform(String name, String mapped, byte[] bytes) {
            if (bytes == null || !"net.minecraft.client.Minecraft".equals(name)) return bytes;
            ClassNode type = new ClassNode();
            new ClassReader(bytes).accept(type, 0);
            for (Object item : type.methods) {
                MethodNode method = (MethodNode)item;
                if ((method.access & Opcodes.ACC_STATIC) == 0) continue;
                InsnList code = method.instructions;
                boolean frame = false;
                for (AbstractInsnNode insn : code.toArray()) {
                    if (insn.getOpcode() == Opcodes.NEW &&
                        ((TypeInsnNode)insn).desc.equals("java/awt/Frame")) frame = true;
                }
                if (!frame) continue;
                for (AbstractInsnNode insn : code.toArray()) {
                    if (insn.getOpcode() == Opcodes.SIPUSH) {
                        // The old clients otherwise draw only the lower left of the Surface.
                        IntInsnNode value = (IntInsnNode)insn;
                        if (value.operand == 854) value.operand = Integer.getInteger("cheems.surface.width",854);
                        if (value.operand == 480) value.operand = Integer.getInteger("cheems.surface.height",480);
                    } else if (insn.getOpcode() == Opcodes.NEW && desktop(((TypeInsnNode)insn).desc)) {
                        code.set(insn,new InsnNode(Opcodes.ACONST_NULL));
                    } else if (insn instanceof MethodInsnNode) {
                        MethodInsnNode call = (MethodInsnNode)insn;
                        if (!desktop(call.owner) || call.getOpcode()==Opcodes.INVOKESTATIC) continue;
                        if (Type.getReturnType(call.desc).getSort()!=Type.VOID)
                            throw new IllegalStateException("Unsupported AWT call: "+call.name);
                        Type[] args = Type.getArgumentTypes(call.desc);
                        for (int i=args.length-1;i>=0;i--) {
                            code.insertBefore(call,new InsnNode(args[i].getSize()==2?Opcodes.POP2:Opcodes.POP));
                        }
                        code.set(call,new InsnNode(Opcodes.POP));
                    }
                }
            }
            ClassWriter writer = new ClassWriter(0);
            type.accept(writer);
            return writer.toByteArray();
        }
    }
}
