/** Load the actual ModLauncher 8 verification handler without running the game. */
public final class ForgeJarProbe {
    public static void main(String[] args) throws Exception {
        Class.forName("cpw.mods.modlauncher.SecureJarHandler");
        System.out.println("PASS "+args[0]+" SecureJarHandler");
    }
}
