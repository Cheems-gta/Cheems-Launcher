package org.apache.logging.log4j.core.helpers;

/**
 * Forge 1.7.10 and 1.8.9 reference the old Log4j helper when they initialize
 * FMLNetworkHandler and FMLProxyPacket. Keep the current logging runtime.
 */
public final class Integers {
    private Integers() {}

    public static int parseInt(String value, int fallback) {
        if (value == null || value.isEmpty()) return fallback;
        try {
            return Integer.parseInt(value);
        } catch (NumberFormatException invalid) {
            return fallback;
        }
    }
}
