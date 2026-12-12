package com.tungsten.fcl.activity

import android.os.Binder
import android.os.IBinder
import android.os.Parcel
import android.os.Process
import android.os.SystemClock
import io.flutter.plugin.common.MethodCall

/** Keep the Microsoft token out of intents, saved instance state and disk. */
internal class GameSession(call: MethodCall) : Binder() {
    private var pending: MethodCall? = call
    private val deadline = SystemClock.elapsedRealtime() + 30_000

    @Synchronized
    override fun onTransact(code: Int, data: Parcel, reply: Parcel?, flags: Int): Boolean {
        if (code != IBinder.FIRST_CALL_TRANSACTION) return super.onTransact(code, data, reply, flags)
        check(Binder.getCallingUid() == Process.myUid() && reply != null)
        val call = checkNotNull(pending)
        pending = null
        check(SystemClock.elapsedRealtime() < deadline)
        reply.writeNoException()
        reply.writeMap(call.arguments as Map<*, *>)
        return true
    }

    companion object {
        fun take(binder: IBinder): MethodCall {
            val request = Parcel.obtain()
            val response = Parcel.obtain()
            try {
                check(binder.transact(IBinder.FIRST_CALL_TRANSACTION, request, response, 0))
                response.readException()
                return MethodCall("launch", response.readHashMap(null))
            } finally {
                request.recycle()
                response.recycle()
            }
        }
    }
}
