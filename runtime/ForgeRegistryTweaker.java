package win.cheems.bootstrap;

import java.io.File;
import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.util.List;
import net.minecraft.launchwrapper.IClassTransformer;
import net.minecraft.launchwrapper.ITweaker;
import net.minecraft.launchwrapper.LaunchClassLoader;
import org.objectweb.asm.*;
import org.objectweb.asm.tree.*;

/**
 * Only used by the pinned Forge 14.23.5.2860 profile. Its object registry
 * calls a private Java 8 reflection helper which disappeared in Java 9.
 * Adapt ObjectHolderRef and the separate EnumHelper at class load time.
 */
public final class ForgeRegistryTweaker implements ITweaker {
    public void acceptOptions(List<String> args, File game, File assets, String profile) {}
    public String getLaunchTarget() { return "net.minecraft.client.main.Main"; }
    public String[] getLaunchArguments() { return new String[0]; }
    public void injectIntoClassLoader(LaunchClassLoader loader) {
        loader.registerTransformer(Adapter.class.getName());
    }
    public static final class Adapter implements IClassTransformer {
        private static final String HOLDER = "net.minecraftforge.registries.ObjectHolderRef";
        private static final String CAPABILITIES = "net.minecraftforge.common.capabilities.CapabilityManager$2";
        public byte[] transform(String name, String mapped, byte[] bytes) {
            if (bytes == null) return null;
            if (LegacyEnums.TARGET.equals(name)) return LegacyEnums.adapt(bytes);
            boolean inject = CAPABILITIES.equals(name);
            if (!inject && !HOLDER.equals(name)) return bytes;
            ClassNode type = new ClassNode();
            new ClassReader(bytes).accept(type, 0);
            int calls = 0;
            for (Object item : type.methods) {
                MethodNode method = (MethodNode)item;
                for (AbstractInsnNode i : method.instructions.toArray()) {
                    if (i.getOpcode() != Opcodes.INVOKESTATIC) continue;
                    MethodInsnNode call = (MethodInsnNode)i;
                    // Forge 2860's field callback also used EnumHelper's removed
                    // Java 8 accessor. Retain its discovery, annotations and timing.
                    if (inject) {
                        if (!call.owner.equals("net/minecraftforge/common/util/EnumHelper") ||
                            !call.name.equals("setFailsafeFieldValue") ||
                            !call.desc.equals("(Ljava/lang/reflect/Field;Ljava/lang/Object;Ljava/lang/Object;)V")) continue;
                        call.owner = "win/cheems/bootstrap/ForgeRegistryTweaker";
                        call.name = "setField";
                        calls++;
                        continue;
                    }
                    if (!call.owner.equals(HOLDER.replace('.','/')+"$FinalFieldHelper")) continue;
                    if (!call.name.equals("makeWritable") && !call.name.equals("setField")) continue;
                    call.owner = "win/cheems/bootstrap/ForgeRegistryTweaker";
                    calls++;
                }
            }
            if (calls != (inject ? 1 : 2)) throw new IllegalStateException("Unknown Forge registry format");
            ClassWriter output = new ClassWriter(0);
            type.accept(output);
            return output.toByteArray();
        }
    }

    public static Field makeWritable(Field field) throws IllegalAccessException {
        if (!Modifier.isStatic(field.getModifiers()) || field.getType().isPrimitive())
            throw new IllegalAccessException("Expected a static registry reference");
        field.setAccessible(true);
        return field;
    }

    public static void setField(Field field, Object receiver, Object value) throws ReflectiveOperationException {
        if (receiver != null || value == null || !field.getType().isInstance(value))
            throw new IllegalAccessException("Invalid registry reference");
        makeWritable(field);
        if (!Modifier.isFinal(field.getModifiers())) {
            field.set(null, value);
            return;
        }
        // A registry entry can be a final static object. Use the runtime's
        // static field base and offset, never an assumed field layout.
        sun.misc.Unsafe access = memory();
        access.putObjectVolatile(access.staticFieldBase(field), access.staticFieldOffset(field), value);
    }

    static sun.misc.Unsafe memory() throws ReflectiveOperationException {
        Field singleton = sun.misc.Unsafe.class.getDeclaredField("theUnsafe");
        singleton.setAccessible(true);
        return (sun.misc.Unsafe)singleton.get(null);
    }
}
