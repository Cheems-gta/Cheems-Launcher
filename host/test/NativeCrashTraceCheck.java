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
        assert NativeCrashTrace.read(new ByteArrayInputStream(new byte[0])).isEmpty();
        try {
            NativeCrashTrace.read(new ByteArrayInputStream(new byte[]{114, 6, 'a'}));
            throw new AssertionError("Accepted truncated trace");
        } catch (IOException expected) {}
    }
}
