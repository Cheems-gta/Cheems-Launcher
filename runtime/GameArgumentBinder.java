package net.kdt.pojavlaunch;

import android.os.Binder;
import android.os.IBinder;
import android.os.Parcel;
import android.os.ParcelFileDescriptor;
import android.os.Process;
import android.os.RemoteException;
import java.util.ArrayList;
import java.util.List;
import java.io.IOException;
import win.cheems.runtime.JvmArguments;

/** One-use capability for the non-exported game process. No session data in Activity extras. */
final class GameArgumentBinder extends Binder {
    private List<String> pending;
    private final long expiresAt;
    GameArgumentBinder(List<String> arguments, long expiresAt) {
        this.pending = new ArrayList<>(arguments);
        this.expiresAt = expiresAt;
    }
    @Override protected synchronized boolean onTransact(int code, Parcel data, Parcel reply, int flags)
            throws RemoteException {
        if (code != FIRST_CALL_TRANSACTION) return super.onTransact(code, data, reply, flags);
        if (Binder.getCallingUid() != Process.myUid() || pending == null || System.currentTimeMillis() >= expiresAt)
            throw new SecurityException("Game session unavailable");
        final List<String> values = pending;
        pending = null;
        try {
            ParcelFileDescriptor[] pipe = ParcelFileDescriptor.createPipe();
            try (ParcelFileDescriptor reader = pipe[0]) {
                new Thread(() -> {
                    try (ParcelFileDescriptor.AutoCloseOutputStream out =
                            new ParcelFileDescriptor.AutoCloseOutputStream(pipe[1])) {
                        JvmArguments.write(out, values);
                    } catch (IOException ignored) {
                        // The receiving game process may have closed.
                    } finally { values.clear(); }
                }, "CheemsGameArguments").start();
                reply.writeNoException();
                reader.writeToParcel(reply, 0);
            }
        } catch (IOException e) { throw new IllegalStateException("Game handoff failed"); }
        return true;
    }
    static ParcelFileDescriptor consume(IBinder source) throws RemoteException {
        Parcel request = Parcel.obtain(), response = Parcel.obtain();
        try {
            if (source == null || !source.transact(FIRST_CALL_TRANSACTION, request, response, 0))
                throw new IllegalStateException("Game handoff unavailable");
            response.readException();
            return ParcelFileDescriptor.CREATOR.createFromParcel(response);
        } finally { request.recycle(); response.recycle(); }
    }
}
