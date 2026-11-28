package win.cheems.runtime;

import java.io.DataInputStream;
import java.io.DataOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.List;

/** Shared by Android and OpenJDK. Each value is an argument, including empty strings. */
public final class JvmArguments {
    private static final int LIMIT = 256;

    private JvmArguments() {}

    public static void write(OutputStream stream, List<String> arguments) throws IOException {
        if (arguments.size() > LIMIT) throw new IOException("Too many launch arguments");
        DataOutputStream out = new DataOutputStream(stream);
        out.writeInt(arguments.size());
        for (String argument : arguments) out.writeUTF(argument);
        out.flush();
    }

    public static String[] read(InputStream stream) throws IOException {
        DataInputStream in = new DataInputStream(stream);
        int count = in.readInt();
        if (count < 0 || count > LIMIT) throw new IOException("Invalid launch argument count");
        String[] arguments = new String[count];
        for (int i = 0; i < count; i++) arguments[i] = in.readUTF();
        if (in.read() != -1) throw new IOException("Unexpected launch data");
        return arguments;
    }
}
