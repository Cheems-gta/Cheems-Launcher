package org.apache.logging.log4j.core.helpers;

/**
 * Binary compatibility for the LiteLoader event and handler classes that
 * predate Log4j's move of Booleans from core.helpers to core.util.
 * The game keeps its current Log4j implementation.
 */
public final class Booleans {
    private Booleans() {}
    public static boolean parseBoolean(String value, boolean fallback) {
        return "true".equalsIgnoreCase(value) || (fallback && !"false".equalsIgnoreCase(value));
    }
}
