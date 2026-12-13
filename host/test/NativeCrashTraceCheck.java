package win.cheems.independent;

import com.google.protobuf.CodedOutputStream;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;

public final class NativeCrashTraceCheck {
    interface Fields { void write(CodedOutputStream out) throws IOException; }

    static byte[] message(Fields fields) throws IOException {
        var buffer = new ByteArrayOutputStream();
        var out = CodedOutputStream.newInstance(buffer);
        fields.write(out);
        out.flush();
        return buffer.toByteArray();
    }

    static byte[] thread(int tid, String file) throws IOException {
        byte[] frame = message(out -> {
            out.writeUInt64(1, 321);
            out.writeString(4, "private_function_and_args");
            out.writeString(6, file);
        });
        return message(out -> {
            out.writeByteArray(2, message(value -> value.writeByteArray(4, frame)));
            out.writeUInt32(1, tid); // Map keys may follow their values.
        });
    }

    public static void main(String[] args) throws Exception {
        byte[] tombstone = message(out -> {
            out.writeByteArray(16, thread(4, "/system/lib64/libunrelated.so"));
            out.writeByteArray(16, thread(8, "/private/path/libjvm.so"));
            out.writeByteArray(10, message(value -> value.writeString(2, "SIGABRT")));
            out.writeUInt32(6, 8);
            out.writeString(14, "JNI DETECTED ERROR IN APPLICATION: secret");
            out.writeString(9, "--accessToken secret");
        });
        String report = NativeCrashTrace.read(new ByteArrayInputStream(tombstone));
        assert report.contains("SIGABRT") && report.contains("JNI") && report.contains("#0 libjvm.so+0x141") : report;
        for (String forbidden : new String[]{"unrelated", "secret", "private", "accessToken"}) {
            assert !report.contains(forbidden) : report;
        }
        byte[] pointerAbort = message(out -> {
            out.writeUInt32(6, 17);
            out.writeByteArray(10, message(value -> value.writeString(2, "SIGABRT")));
            out.writeString(14, "Pointer tag for 0x1234567890 was truncated.");
            out.writeByteArray(16, message(entry -> {
                entry.writeUInt32(1, 17);
                entry.writeByteArray(2, message(value -> {
                    long[] offsets = {0xc2dc4, 0x6a5d4, 0x43e918};
                    for (long offset : offsets) {
                        value.writeByteArray(4, message(frame -> {
                            frame.writeUInt64(1, offset);
                            frame.writeString(6, offset == 0x43e918 ? "/private/libjvm.so" : "/system/lib64/libc.so");
                        }));
                    }
                }));
            }));
        });
        String tagged = NativeCrashTrace.read(new ByteArrayInputStream(pointerAbort));
        assert tagged.contains("SIGABRT") && tagged.contains("堆指针标签被截断") : tagged;
        assert tagged.contains("#0 libc.so+0xc2dc4") && tagged.contains("#1 libc.so+0x6a5d4")
                && tagged.contains("#2 libjvm.so+0x43e918") : tagged;
        assert !tagged.contains("1234567890") && !tagged.contains("private") : tagged;
        assert NativeCrashTrace.read(new ByteArrayInputStream(new byte[0])).isEmpty();
        try {
            NativeCrashTrace.read(new ByteArrayInputStream(new byte[]{114, 6, 'a'}));
            throw new AssertionError("Accepted truncated trace");
        } catch (IOException expected) {}
    }
}
