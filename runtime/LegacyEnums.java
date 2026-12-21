package win.cheems.bootstrap;

import java.lang.invoke.MethodHandles;
import java.lang.invoke.MethodHandle;
import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import org.objectweb.asm.*;
import org.objectweb.asm.tree.*;

/** Compatibility for Forge 14.23.5.2860 EnumHelper on Cheems' Java 21 runtime.
 * Preserve Forge's lookup, validation, registry callbacks and mod files.
 */
public final class LegacyEnums {
    static final String TARGET = "net.minecraftforge.common.util.EnumHelper";
    private static final String SELF = "win/cheems/bootstrap/LegacyEnums";
    private LegacyEnums() {}

    static byte[] adapt(byte[] bytes) {
        ClassNode type = new ClassNode();
        new ClassReader(bytes).accept(type,0);
        if (!type.name.equals(TARGET.replace('.','/'))) return bytes;
        int redirects=0;
        for (Object item: type.methods) {
            MethodNode method=(MethodNode)item;
            if ((method.access & Opcodes.ACC_STATIC)==0) continue;
            if (method.name.equals("setup") && method.desc.equals("()V")) {
                // The old sun.reflect accessors do not exist on Java 21.
                reset(method);
                method.instructions.add(new InsnNode(Opcodes.ICONST_1));
                method.instructions.add(new FieldInsnNode(Opcodes.PUTSTATIC,type.name,"isSetup","Z"));
                method.instructions.add(new InsnNode(Opcodes.RETURN));
                redirects++;
            } else if (method.name.equals("addEnum")) {
                for (AbstractInsnNode insn:method.instructions.toArray()) {
                    if (insn.getOpcode()!=Opcodes.INVOKESTATIC) continue;
                    MethodInsnNode call=(MethodInsnNode)insn;
                    if (type.name.equals(call.owner) && "setFailsafeFieldValue".equals(call.name) &&
                            "(Ljava/lang/reflect/Field;Ljava/lang/Object;Ljava/lang/Object;)V".equals(call.desc)) {
                        call.owner=SELF;
                        call.name="publish";
                        redirects++;
                    }
                }
            } else if ((method.name.equals("getConstructorAccessor") && method.desc.equals("(Ljava/lang/Class;[Ljava/lang/Class;)Ljava/lang/Object;")) ||
                       (method.name.equals("makeEnum") && method.desc.equals("(Ljava/lang/Class;Ljava/lang/String;I[Ljava/lang/Class;[Ljava/lang/Object;)Ljava/lang/Enum;")) ||
                       (method.name.equals("cleanEnumCache") && method.desc.equals("(Ljava/lang/Class;)V"))) {
                reset(method);
                int slot=0;
                for (Type arg:Type.getArgumentTypes(method.desc))
                    method.instructions.add(new VarInsnNode(arg.getOpcode(Opcodes.ILOAD),slot++));
                method.instructions.add(new MethodInsnNode(Opcodes.INVOKESTATIC,SELF,method.name,method.desc));
                method.instructions.add(new InsnNode(Type.getReturnType(method.desc).getOpcode(Opcodes.IRETURN)));
                redirects++;
            }
        }
        if (redirects!=5) throw new IllegalStateException("Unknown Forge EnumHelper layout");
        ClassWriter result=new ClassWriter(ClassWriter.COMPUTE_MAXS);
        type.accept(result);
        return result.toByteArray();
    }

    private static void reset(MethodNode method) {
        method.instructions.clear();
        method.tryCatchBlocks.clear();
        if (method.localVariables!=null) method.localVariables.clear();
    }

    public static Object getConstructorAccessor(Class<?> type, Class<?>[] extra) throws Exception {
        if (!type.isEnum() || type.getClassLoader()==null) throw new IllegalArgumentException("Expected game enum");
        Class<?>[] signature=new Class<?>[extra.length+2];
        signature[0]=String.class;
        signature[1]=int.class;
        System.arraycopy(extra,0,signature,2,extra.length);
        java.lang.reflect.Constructor<?> constructor=type.getDeclaredConstructor(signature);
        constructor.setAccessible(true);
        return MethodHandles.lookup().unreflectConstructor(constructor).asFixedArity();
    }

    public static Enum<?> makeEnum(Class<?> type,String name,int ordinal,Class<?>[] extra,Object[] values) throws Throwable {
        MethodHandle constructor=(MethodHandle)getConstructorAccessor(type,extra);
        Object[] params=new Object[extra.length+2];
        params[0]=name;
        params[1]=ordinal;
        if (extra.length>0) System.arraycopy(values,0,params,2,extra.length);
        return (Enum<?>)type.cast(constructor.invokeWithArguments(params));
    }

    public static void publish(Field field,Object target,Object values) throws Exception {
        Class<?> type=field.getDeclaringClass();
        if (!type.isEnum() || type.getClassLoader()==null || field.getType().getComponentType()!=type ||
                !field.isSynthetic() || !Modifier.isStatic(field.getModifiers()) ||
                target!=null || values==null || values.getClass()!=field.getType())
            throw new IllegalArgumentException("Expected enum backing array");
        ForgeRegistryTweaker.setField(field,null,values);
    }

    public static void cleanEnumCache(Class<?> type) throws Exception {
        if (!type.isEnum() || type.getClassLoader()==null) throw new IllegalArgumentException("Expected game enum");
        // HotSpot caches both the array and the name index. Invalidate only these
        // two references on the expanded enum, without opening java.lang to mods.
        sun.misc.Unsafe access=ForgeRegistryTweaker.memory();
        for (String name:new String[]{"enumConstants","enumConstantDirectory"}) {
            Field cache=Class.class.getDeclaredField(name);
            if (cache.getType().isPrimitive() || Modifier.isStatic(cache.getModifiers()))
                throw new IllegalStateException("Unexpected enum cache");
            access.putObjectVolatile(type,access.objectFieldOffset(cache),null);
        }
    }
}
