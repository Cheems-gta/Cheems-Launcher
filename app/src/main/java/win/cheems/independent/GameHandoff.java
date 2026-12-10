package win.cheems.independent;

import android.os.Binder;
import android.os.IBinder;
import android.os.Parcel;
import android.os.Process;
import android.os.RemoteException;
import android.os.SystemClock;

final class GameHandoff extends Binder {
    private VanillaLaunch.Plan pending;
    private final long until;

    GameHandoff(VanillaLaunch.Plan plan, long sessionExpiry) {
        pending = plan;
        until = Math.min(sessionExpiry, SystemClock.elapsedRealtime() + 30000);
    }

    @Override protected synchronized boolean onTransact(int code, Parcel request, Parcel reply, int flags)
            throws RemoteException {
        if (code != FIRST_CALL_TRANSACTION) return super.onTransact(code, request, reply, flags);
        if (reply == null || Binder.getCallingUid() != Process.myUid()) throw new SecurityException();
        VanillaLaunch.Plan plan = pending;
        pending = null;
        if (plan == null || SystemClock.elapsedRealtime() >= until) {
            reply.writeException(new IllegalStateException("Game session unavailable"));
        } else {
            reply.writeNoException();
            reply.writeString(plan.classpath);
            reply.writeStringArray(plan.gameArguments);
            reply.writeString(plan.logOption);
        }
        return true;
    }

    static VanillaLaunch.Plan take(IBinder binder) throws RemoteException {
        if (binder == null) throw new IllegalStateException("No game session");
        Parcel request = Parcel.obtain();
        Parcel reply = Parcel.obtain();
        try {
            if (!binder.transact(FIRST_CALL_TRANSACTION, request, reply, 0)) {
                throw new IllegalStateException("No game session");
            }
            reply.readException();
            return new VanillaLaunch.Plan(reply.readString(), reply.createStringArray(), reply.readString());
        } finally {
            reply.recycle();
            request.recycle();
        }
    }
}
