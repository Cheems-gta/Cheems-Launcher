import javax.script.ScriptEngine;

/** Desktop-only Java 21 test. Pass just one pinned Forge profile on the classpath. */
public final class ForgeScriptingProbe {
    public static void main(String[] args) throws Exception {
        var create = Class.forName("net.minecraftforge.coremod.NashornFactory").getDeclaredMethod("createEngine");
        create.setAccessible(true);
        var engine = (ScriptEngine) create.invoke(null);
        var result = engine.eval("function add(a,b) { return a+b; } add(40,2)");
        if (!(result instanceof Number n) || n.intValue()!=42) throw new AssertionError();
        System.out.println("PASS "+args[0]+" "+engine.getFactory().getEngineName());
    }
}
