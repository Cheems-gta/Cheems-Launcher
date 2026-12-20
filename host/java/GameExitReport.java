package win.cheems.independent;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.AlertDialog;
import android.app.ApplicationExitInfo;
import android.content.Context;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.os.Build;
import android.system.Os;
import android.system.OsConstants;
import android.util.AtomicFile;
import java.io.DataInputStream;
import java.io.DataOutputStream;
import java.io.FileOutputStream;
import java.io.File;
import java.io.IOException;
import java.io.RandomAccessFile;
import java.nio.charset.StandardCharsets;

public final class GameExitReport {
    private GameExitReport() {}

    // Call only with the launcher's own fixed diagnostics, never Throwable text or raw log lines.
    static void remember(Context context, long attempt, String summary) {
        try {
            new ErrorHistory(context.getNoBackupFilesDir()).save(attempt, summary);
        } catch (IOException | RuntimeException unavailable) {
            android.util.Log.w("Cheems", "Could not store game error summary");
        }
    }

    static void rememberPreparation(Context context, String detail) {
        remember(context, 0, detail + environment(context));
    }

    public static void show(Activity activity, String report, Runnable close) {
        var dialog = new AlertDialog.Builder(activity).setTitle("Minecraft 启动中断")
                .setMessage(report)
                .setNeutralButton("复制诊断", (window, which) -> {
                    ClipboardManager clipboard = activity.getSystemService(ClipboardManager.class);
                    if (clipboard != null) clipboard.setPrimaryClip(ClipData.newPlainText("Cheems 启动诊断", report));
                    if (close != null) close.run();
                })
                .setPositiveButton("关闭", (window, which) -> { if (close != null) close.run(); });
        if (close != null) dialog.setOnCancelListener(window -> close.run());
        dialog.show();
    }

    public static String stage(int value) {
        return switch (value) {
            case 1 -> "载入 Android 窗口库";
            case 2 -> "初始化 MobileGlues 图形窗口";
            case 3 -> "使用低分辨率重新初始化图形窗口";
            case 4 -> "启动 Java 虚拟机";
            case 5 -> "运行 Minecraft 客户端";
            case 6 -> "运行 Minecraft 客户端（低分辨率）";
            case 8 -> "准备游戏窗口";
            case 9 -> "装载原生库与渲染器";
            case 10 -> "进入 JLI 启动流程";
            case 13 -> "加载器入口异常退出";
            case 12 -> "初始化 Vulkan 和 Mesa Zink 图形窗口";
            case 11 -> "运行 Minecraft 客户端";
            case 7 -> "启动 Java 虚拟机（低分辨率）";
            default -> "未记录到启动阶段";
        };
    }

    public static void rememberStage(File instance, long attempt, int stage, int heap) {
        AtomicFile state = new AtomicFile(new File(instance, ".cheems-launch-state"));
        FileOutputStream output = null;
        try {
            output = state.startWrite();
            DataOutputStream data = new DataOutputStream(output);
            data.writeLong(attempt);
            data.writeInt(stage);
            data.writeInt(heap);
            data.flush();
            state.finishWrite(output);
        } catch (IOException ignored) {
            if (output != null) state.failWrite(output);
        }
    }

    public static String lastStage(File instance, long attempt) {
        AtomicFile state = new AtomicFile(new File(instance, ".cheems-launch-state"));
        try (var input = new DataInputStream(state.openRead())) {
            if (attempt <= 0 || input.readLong() != attempt) return "";
            return "\n最后启动阶段 · " + stage(input.readInt()) + " · Java 堆上限 " + input.readInt() + " MiB";
        } catch (IOException unavailable) {
            return "";
        }
    }

    public static String logHint(File gameDirectory, long startedAt) {
        if (startedAt <= 0) return "";
        File directory = new File(gameDirectory,"crash-reports");
        try {
            File root=gameDirectory.getCanonicalFile();
            File newest=null;
            if (directory.getCanonicalFile().equals(new File(root,"crash-reports"))) {
                File[] reports=directory.listFiles((d,n)->n.startsWith("crash-") && n.endsWith(".txt"));
                if (reports!=null) for (File candidate:reports) {
                    if (candidate.lastModified()>=startedAt && candidate.lastModified()<=System.currentTimeMillis()+2000L &&
                            (newest==null || candidate.lastModified()>newest.lastModified()) && candidate.isFile() &&
                            candidate.getCanonicalFile().equals(new File(root,"crash-reports/"+candidate.getName()))) newest=candidate;
                }
            }
            if (newest!=null) {
                String report=readHint(newest,true);
                if (!report.isEmpty()) return report;
            }
        } catch(IOException | SecurityException ignored) { /* Fall back to the instance log. */ }
        File log = new File(gameDirectory, "logs/latest.log");
        if (!log.isFile() || log.lastModified() < startedAt) return "";
        return readHint(log,false);
    }

    private static String readHint(File log, boolean fromStart) {
        try (var stream = new RandomAccessFile(log, "r")) {
            long end = stream.length();
            long start = fromStart ? 0 : Math.max(0, end - 65536);
            stream.seek(start);
            byte[] tail = new byte[(int)Math.min(65536L,end - start)];
            stream.readFully(tail);
            GameCrashAnalysis cause = GameCrashAnalysis.fromLog(new String(tail, StandardCharsets.UTF_8));
            return cause == null ? "" : cause.report();
        } catch (IOException unavailable) {
            return "";
        }
    }

    private static final String MISSING_TRACE = "\n系统未提供可读取的原生调用栈";

    private static String nativeDetail(ApplicationExitInfo exit) {
        if (Build.VERSION.SDK_INT < 31 || exit.getReason() != ApplicationExitInfo.REASON_CRASH_NATIVE) return "";
        try (var trace = exit.getTraceInputStream()) {
            if (trace != null) {
                String detail = NativeCrashTrace.read(trace);
                if (!detail.isEmpty()) return detail;
            }
        } catch (IOException | RuntimeException unavailable) {
            // Android may rotate the tombstone independently of the process exit record.
        }
        return MISSING_TRACE;
    }

    public static String describe(Context context, long startedAt) {
        return describe(context, startedAt, false);
    }

    public static String deviceInfo() {
        return "\nAndroid API " + Build.VERSION.SDK_INT + " · " + Build.SUPPORTED_ABIS[0]
                + " · 内存页 " + Os.sysconf(OsConstants._SC_PAGESIZE) + " 字节";
    }

    private static String environment(Context context) {
        String device = deviceInfo();
        try {
            String version = context.getPackageManager().getPackageInfo(context.getPackageName(), 0).versionName;
            if (version != null) device += "\n启动器构建 · " + version;
        } catch (android.content.pm.PackageManager.NameNotFoundException | RuntimeException unavailable) {
            // An optional build label must not prevent reporting a game crash.
        }
        return device;
    }

    public static String describe(Context context, long startedAt, boolean allowNormalExit) {
        String device = environment(context);
        String reason = "未取得安卓退出记录";
        if (Build.VERSION.SDK_INT >= 30 && startedAt > 0) {
            ActivityManager manager = context.getSystemService(ActivityManager.class);
            if (manager != null) {
                String gameProcess = context.getPackageName() + ":game";
                for (int poll = 0; poll < 5; poll++) {
                    for (ApplicationExitInfo exit : manager.getHistoricalProcessExitReasons(null, 0, 16)) {
                        if (gameProcess.equals(exit.getProcessName()) && exit.getTimestamp() >= startedAt) {
                            if (allowNormalExit && exit.getReason() == ApplicationExitInfo.REASON_EXIT_SELF
                                    && exit.getStatus() == 0) return "";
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
                            byte[] summary = exit.getProcessStateSummary();
                            if (summary != null && summary.length == 3) {
                                int heap = Byte.toUnsignedInt(summary[1]) * 256 + Byte.toUnsignedInt(summary[2]);
                                reason += "\n" + stage(summary[0]) + " · Java 堆上限 " + heap + " MiB";
                            }
                            String trace = nativeDetail(exit);
                            reason += trace;
                            if (exit.getReason() == ApplicationExitInfo.REASON_SIGNALED
                                    && exit.getStatus() == OsConstants.SIGABRT) {
                                // The debuggerd tombstone can arrive after the initial signal record.
                                break;
                            }
                            if (MISSING_TRACE.equals(trace)) break;
                            return reason + device;
                        }
                    }
                    if (poll < 4) android.os.SystemClock.sleep(750);
                }
            }
        }
        return reason + device;
    }
}
