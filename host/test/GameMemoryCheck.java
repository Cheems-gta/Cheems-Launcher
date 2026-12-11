package win.cheems.independent;

public final class GameMemoryCheck {
    private static long mib(long value) {
        return value * 1024 * 1024;
    }

    public static void main(String[] args) {
        assert GameMemory.heapMiB(0, 0, 0, false) == 768;
        assert GameMemory.heapMiB(mib(3000), mib(1000), mib(200), false) == 512;
        assert GameMemory.heapMiB(mib(8000), mib(4000), mib(200), false) == 1536;
        assert GameMemory.heapMiB(mib(8000), mib(4000), mib(200), true) == 768;
    }
}
