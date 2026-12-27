package win.cheems.bootstrap;

import java.io.File;
import java.util.List;
import net.minecraft.launchwrapper.IClassTransformer;
import net.minecraft.launchwrapper.ITweaker;
import net.minecraft.launchwrapper.LaunchClassLoader;
import org.objectweb.asm.*;
import org.objectweb.asm.tree.*;

/** Java 21 adapter restricted to the two pre-1.12 Forge profiles. */
public final class EarlyRegistryTweaker implements ITweaker {
    public void acceptOptions(List<String> args, File game, File assets, String profile) {}
    public String getLaunchTarget() { return "net.minecraft.client.main.Main"; }
    public String[] getLaunchArguments() { return new String[0]; }
    public void injectIntoClassLoader(LaunchClassLoader loader) {
        loader.registerTransformer(Adapter.class.getName());
    }
    public static final class Adapter implements IClassTransformer {
        private static final String BRIDGE="win/cheems/bootstrap/ForgeRegistryTweaker";
        public byte[] transform(String name, String mapped, byte[] bytes) {
            if (bytes == null) return null;
            if (LegacyEnums.TARGET.equals(name)) return LegacyEnums.adapt(bytes);
            if ("cpw.mods.fml.common.registry.ObjectHolderRef".equals(name)
                    || "cpw.mods.fml.common.registry.ItemStackHolderRef".equals(name)
                    || "net.minecraftforge.fml.common.registry.ObjectHolderRef".equals(name)
                    || "net.minecraftforge.fml.common.registry.ItemStackHolderRef".equals(name))
                return earlyHolder(name,bytes);
            return bytes;
        }

        // Forge 1.7.10 and 1.8.9 inline the old FieldAccessor calls in apply().
        // Preserve their lookup, null handling and the original exception handler.
        private static byte[] earlyHolder(String name, byte[] source) {
            ClassNode type = new ClassNode();
            new ClassReader(source).accept(type,0);
            if (!type.name.equals(name.replace('.','/'))) throw new IllegalStateException(name);
            int changed = 0;
            for (Object item : type.methods) {
                MethodNode method = (MethodNode)item;
                if ("makeWritable".equals(method.name) && "(Ljava/lang/reflect/Field;)V".equals(method.desc)) {
                    method.instructions.clear();
                    method.tryCatchBlocks.clear();
                    if (method.localVariables != null) method.localVariables.clear();
                    method.instructions.add(new VarInsnNode(Opcodes.ALOAD,0));
                    method.instructions.add(new MethodInsnNode(Opcodes.INVOKESTATIC,BRIDGE,"makeWritable",
                            "(Ljava/lang/reflect/Field;)Ljava/lang/reflect/Field;"));
                    method.instructions.add(new InsnNode(Opcodes.POP));
                    method.instructions.add(new InsnNode(Opcodes.RETURN));
                    changed++;
                } else if ("apply".equals(method.name) && "()V".equals(method.desc)) {
                    AbstractInsnNode start=null, end=null;
                    int invokes=0;
                    boolean gotField=false, gotSetter=false;
                    for (AbstractInsnNode i : method.instructions.toArray()) {
                        if (i instanceof FieldInsnNode) {
                            FieldInsnNode f=(FieldInsnNode)i;
                            if (type.name.equals(f.owner)) {
                                if (i.getOpcode()==Opcodes.GETSTATIC && "newFieldAccessor".equals(f.name)) start=i;
                                if (start!=null && "fieldAccessorSet".equals(f.name)) gotSetter=true;
                                if (start!=null && "field".equals(f.name) && "Ljava/lang/reflect/Field;".equals(f.desc)) gotField=true;
                            }
                        }
                        if (start==null) continue;
                        if (i instanceof JumpInsnNode || i instanceof FrameNode) break;
                        if (i instanceof MethodInsnNode) {
                            MethodInsnNode call=(MethodInsnNode)i;
                            if ("java/lang/reflect/Method".equals(call.owner) && "invoke".equals(call.name)) invokes++;
                        }
                        if (i.getOpcode()==Opcodes.POP) { end=i; break; }
                    }
                    if (end==null || invokes!=2 || !gotSetter || !gotField) throw new IllegalStateException(name);
                    // Both pinned FML implementations store the resolved object in local 1.
                    InsnList replacement=new InsnList();
                    replacement.add(new VarInsnNode(Opcodes.ALOAD,0));
                    replacement.add(new FieldInsnNode(Opcodes.GETFIELD,type.name,"field","Ljava/lang/reflect/Field;"));
                    replacement.add(new InsnNode(Opcodes.ACONST_NULL));
                    replacement.add(new VarInsnNode(Opcodes.ALOAD,1));
                    replacement.add(new MethodInsnNode(Opcodes.INVOKESTATIC,BRIDGE,"setField",
                            "(Ljava/lang/reflect/Field;Ljava/lang/Object;Ljava/lang/Object;)V"));
                    method.instructions.insertBefore(start,replacement);
                    AbstractInsnNode after=end.getNext();
                    while (start!=after) {
                        AbstractInsnNode next=start.getNext();
                        if (start.getOpcode()>=0) method.instructions.remove(start);
                        start=next;
                    }
                    changed++;
                }
            }
            if (changed!=2) throw new IllegalStateException("Unknown Forge holder: "+name);
            ClassWriter writer=new ClassWriter(ClassWriter.COMPUTE_MAXS);
            type.accept(writer);
            return writer.toByteArray();
        }
    }
}
