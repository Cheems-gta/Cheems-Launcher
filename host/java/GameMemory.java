package win.cheems.independent;

final class GameMemory {
    private static final long MIB = 1024 * 1024;

    private GameMemory() {}

    static int heapMiB(long totalBytes, long availableBytes, long thresholdBytes, boolean compatibilityMode) {
        if (totalBytes <= 0 || availableBytes <= 0) return 768;
        // Reserve room for Android and for allocations outside the Java heap.
        long freeMiB = Math.max(0, availableBytes - Math.max(thresholdBytes, 384 * MIB)) / MIB;
        long budgetMiB = Math.min(totalBytes / (4 * MIB), freeMiB * 2 / 3);
        int ceiling = compatibilityMode ? 768 : 1536;
        return (int)Math.max(512, Math.min(ceiling, budgetMiB / 64 * 64));
    }
}
