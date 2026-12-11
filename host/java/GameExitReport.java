package win.cheems.independent;

import android.app.ActivityManager;
import android.app.ApplicationExitInfo;
import android.content.Context;
import android.os.Build;
import android.system.Os;
import android.system.OsConstants;

final class GameExitReport {
    private GameExitReport() {}

    static String describe(Context context, long startedAt) {
        String reason = "未取得安卓退出记录";
        if (Build.VERSION.SDK_INT >= 30 && startedAt > 0) {
            ActivityManager manager = context.getSystemService(ActivityManager.class);
            if (manager != null) {
                String gameProcess = context.getPackageName() + ":game";
                for (ApplicationExitInfo exit : manager.getHistoricalProcessExitReasons(null, 0, 16)) {
                    if (gameProcess.equals(exit.getProcessName()) && exit.getTimestamp() >= startedAt) {
                        reason = switch (exit.getReason()) {
                            case ApplicationExitInfo.REASON_CRASH -> "Java 崩溃";
                            case ApplicationExitInfo.REASON_CRASH_NATIVE -> "原生组件崩溃";
                            case ApplicationExitInfo.REASON_LOW_MEMORY -> "系统因内存不足结束了游戏";
                            case ApplicationExitInfo.REASON_ANR -> "游戏无响应";
                            case ApplicationExitInfo.REASON_SIGNALED -> "游戏被系统信号终止";
                            case ApplicationExitInfo.REASON_EXIT_SELF -> "游戏进程主动退出";
                            default -> "游戏进程退出";
                        };
                        reason += "（退出类型 " + exit.getReason() + "，状态 " + exit.getStatus() + "）";
                        break;
                    }
                }
            }
        }
        return reason + "\nAndroid API " + Build.VERSION.SDK_INT + " · " + Build.SUPPORTED_ABIS[0]
                + " · 内存页 " + Os.sysconf(OsConstants._SC_PAGESIZE) + " 字节";
    }
}
