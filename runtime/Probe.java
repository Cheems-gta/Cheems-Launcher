public final class Probe {
    private static native boolean drawFrame(long window);

    public static int check(long window) {
        if (!drawFrame(window)) return -18;
        return Runtime.version().feature();
    }
}
