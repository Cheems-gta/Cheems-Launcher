package win.cheems.independent;

import com.google.protobuf.CodedInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;

/** Reads the selected fields of AOSP debuggerd/proto/tombstone.proto. */
final class NativeCrashTrace {
    private static final Pattern LIBRARY = Pattern.compile("[a-zA-Z0-9_.+-]{1,80}\\.so");
    private static final int MAX_FRAMES = 12;

    static String read(InputStream stream) throws IOException {
        CodedInputStream input = CodedInputStream.newInstance(stream);
        input.setSizeLimit(32 * 1024 * 1024);
        Map<Integer, String> threads = new HashMap<>();
        int crashedTid = 0;
        String cause = "";
        String signal = "";
        for (int tag; (tag = input.readTag()) != 0;) {
            switch (tag) {
                case 48 -> crashedTid = input.readUInt32(); // Tombstone.tid
                case 82 -> signal = signal(input);          // Tombstone.signal_info
                case 114 -> cause = abortCategory(string(input, 8192));
                case 130 -> threadEntry(input, threads);    // Tombstone.threads
                default -> skip(input, tag);
            }
        }
        String stack = threads.getOrDefault(crashedTid, "");
        if (signal.isEmpty() && cause.isEmpty() && stack.isEmpty()) return "";
        StringBuilder report = new StringBuilder();
        if (!signal.isEmpty()) report.append("\n原生信号 · ").append(signal);
        if (!cause.isEmpty()) report.append("\n终止信息 · ").append(cause);
        if (!stack.isEmpty()) report.append("\n崩溃线程调用栈").append(stack);
        return report.toString();
    }

    private static String signal(CodedInputStream input) throws IOException {
        int limit = input.pushLimit(input.readRawVarint32());
        String name = "";
        for (int tag; (tag = input.readTag()) != 0;) {
            if (tag == 18) {
                String value = string(input, 16);
                if (value.matches("SIG[A-Z0-9]{2,10}")) name = value;
            } else skip(input, tag);
        }
        input.popLimit(limit);
        return name;
    }

    private static void threadEntry(CodedInputStream input, Map<Integer, String> threads) throws IOException {
        int limit = input.pushLimit(input.readRawVarint32());
        int tid = 0;
        String stack = "";
        for (int tag; (tag = input.readTag()) != 0;) {
            if (tag == 8) tid = input.readUInt32();
            else if (tag == 18) stack = thread(input);
            else skip(input, tag);
        }
        input.popLimit(limit);
        if (tid > 0 && !stack.isEmpty()) {
            if (threads.size() >= 4096) throw new IOException("Too many threads");
            threads.put(tid, stack);
        }
    }

    private static String thread(CodedInputStream input) throws IOException {
        int limit = input.pushLimit(input.readRawVarint32());
        StringBuilder stack = new StringBuilder();
        int index = 0;
        for (int tag; (tag = input.readTag()) != 0;) {
            if (tag == 34 && index < MAX_FRAMES) {
                String frame = frame(input);
                if (!frame.isEmpty()) stack.append("\n#").append(index).append(" ").append(frame);
                index++;
            } else skip(input, tag);
        }
        input.popLimit(limit);
        return stack.toString();
    }

    private static String frame(CodedInputStream input) throws IOException {
        int limit = input.pushLimit(input.readRawVarint32());
        String library = "";
        long offset = 0;
        for (int tag; (tag = input.readTag()) != 0;) {
            if (tag == 8) offset = input.readUInt64();
            else if (tag == 50) {
                String path = string(input, 4096);
                String base = path.substring(path.lastIndexOf('/') + 1);
                if (LIBRARY.matcher(base).matches() || base.equals("linker64")) library = base;
            } else skip(input, tag);
        }
        input.popLimit(limit);
        return library.isEmpty() ? "" : library + "+0x" + Long.toHexString(offset);
    }

    private static String abortCategory(String message) {
        String lower = message.toLowerCase(Locale.ROOT);
        if (lower.contains("pointer tag") && lower.contains("truncated")) return "安卓检测到堆指针标签被截断";
        if (lower.contains("jni detected error")) return "安卓检测到 JNI 调用错误";
        if (lower.contains("scudo error")) return "原生内存分配器检测到错误";
        if (lower.contains("fortify:")) return "系统 C 库安全检查失败";
        if (lower.contains("assertion") && lower.contains("failed")) return "原生组件断言失败";
        return message.isEmpty() ? "" : "系统记录了未分类的终止信息";
    }

    private static String string(CodedInputStream input, int maxBytes) throws IOException {
        int bytes = input.readRawVarint32();
        if (bytes > maxBytes) {
            input.skipRawBytes(bytes);
            return "";
        }
        return new String(input.readRawBytes(bytes), StandardCharsets.UTF_8);
    }

    private static void skip(CodedInputStream input, int tag) throws IOException {
        if (!input.skipField(tag)) throw new IOException("Unexpected end group");
    }
}
