package win.cheems.independent;

import android.app.Activity;
import android.net.LocalServerSocket;
import android.net.LocalSocket;
import android.system.Os;
import android.view.MotionEvent;
import android.view.View;
import java.io.*;
import java.nio.ByteBuffer;
import java.util.UUID;
import top.fifthlight.touchcontroller.proxy.client.LauncherProxyClient;
import top.fifthlight.touchcontroller.proxy.client.MessageTransport;
import top.fifthlight.touchcontroller.proxy.client.android.TouchControllerLayout;
import top.fifthlight.touchcontroller.proxy.message.InitializeMessage;

/** Android transport for the upstream client. Only a game in this app may take input.
 * The generic upstream listener accepts arbitrary peers and re-accepts after EOF;
 * Cheems needs a single authenticated peer and a disconnect hook for fallback. */
final class TouchSession implements MessageTransport {
    private static final String ENV = "TOUCH_CONTROLLER_PROXY_SOCKET";
    private final String name = "cheems." + UUID.randomUUID();
    private final LocalServerSocket server;
    private final Activity activity;
    private final java.util.function.Consumer<Boolean> switchInput;
    private final LauncherProxyClient client;
    private volatile LocalSocket peer;
    private volatile boolean closed;
    private boolean ready;
    private DataInputStream input;
    private volatile OutputStream output;
    private TouchControllerLayout layout;
    private boolean gesture;

    static TouchSession start(Activity owner, java.util.function.Consumer<Boolean> switchInput) {
        try {
            return new TouchSession(owner, switchInput);
        } catch (Exception | LinkageError unavailable) {
            android.util.Log.w("CheemsInput","TouchController unavailable, keeping local controls");
            return null;
        }
    }

    private TouchSession(Activity owner, java.util.function.Consumer<Boolean> change) throws Exception {
        activity = owner;
        switchInput = change;
        client = new LauncherProxyClient(this);
        server = new LocalServerSocket(name);
        try {
            Os.setenv(ENV, name, true);
            client.run();
        } catch (Exception | LinkageError error) {
            close();
            throw error;
        }
    }

    // Run on the game activity's UI thread. Never forward a partial gesture after focus changes.
    boolean dispatch(MotionEvent event, View game) {
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN) {
            if (gesture) reset();
            if (closed || !game.hasWindowFocus() || game.getWidth() == 0 || game.getHeight() == 0)
                return true;
            if (layout == null) layout = new TouchControllerLayout(activity);
            layout.setClient(client);
            layout.layout(0,0,game.getWidth(),game.getHeight());
            gesture = true;
        }
        if (!gesture) return true;
        if (layout.getWidth()!=game.getWidth() || layout.getHeight()!=game.getHeight()) {
            reset();
            return true;
        }
        int[] origin = new int[2];
        game.getLocationInWindow(origin);
        MotionEvent local = MotionEvent.obtain(event);
        try {
            local.offsetLocation(-origin[0],-origin[1]);
            layout.dispatchTouchEvent(local);
        } finally { local.recycle(); }
        if (event.getActionMasked()==MotionEvent.ACTION_CANCEL || event.getActionMasked()==MotionEvent.ACTION_UP)
            gesture = false;
        return true;
    }

    void reset() {
        gesture = false;
        if (layout != null) {
            client.clearPointer();
            layout.setClient(null);
            layout = null;
        }
    }

    @Override public boolean receive(ByteBuffer target) {
        try {
            if (peer == null) {
                LocalSocket socket = server.accept();
                peer = socket;
                if (closed || socket.getPeerCredentials().getUid()!=android.os.Process.myUid()) {
                    socket.close();
                    close();
                    return false;
                }
                input = new DataInputStream(socket.getInputStream());
                output = socket.getOutputStream();
            }
            int length = input.readUnsignedByte();
            if (length < 4 || length > target.remaining()) throw new IOException();
            byte[] packet = new byte[length];
            input.readFully(packet);
            if (!ready && length==4 && ByteBuffer.wrap(packet).getInt()==InitializeMessage.INSTANCE.getType()) {
                ready = true;
                activity.runOnUiThread(() -> { if (!closed) switchInput.accept(true); });
            }
            target.put(packet);
            return true;
        } catch (IOException failure) {
            close();
            return false;
        }
    }

    @Override public void send(ByteBuffer data) {
        if (closed || output==null || data.remaining()>255) return;
        byte[] frame = new byte[data.remaining()+1];
        frame[0] = (byte)data.remaining();
        data.get(frame,1,frame.length-1);
        try { output.write(frame); } catch (IOException disconnected) { close(); }
    }

    @Override public synchronized void close() {
        if (closed) return;
        closed = true;
        client.close();
        try { Os.unsetenv(ENV); } catch (Exception ignored) {}
        try { if (peer!=null) peer.shutdownInput(); } catch (IOException ignored) {}
        try { if (peer!=null) peer.close(); } catch (IOException ignored) {}
        try { server.close(); } catch (IOException ignored) {}
        activity.runOnUiThread(() -> switchInput.accept(false));
    }
}
