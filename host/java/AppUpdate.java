package win.cheems.independent;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import androidx.core.content.FileProvider;
import java.io.File;
import java.io.IOException;
import java.util.Arrays;

/** Only expose the one validated, private update file to Android's installer. */
final class AppUpdate {
    private static int flags() {
        return Build.VERSION.SDK_INT >= 28 ? PackageManager.GET_SIGNING_CERTIFICATES : PackageManager.GET_SIGNATURES;
    }
    static long version(PackageInfo info) {
        return Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
    }
    private static Signature[] signers(PackageInfo info) {
        return Build.VERSION.SDK_INT >= 28 ? info.signingInfo.getApkContentsSigners() : info.signatures;
    }
    static PackageInfo current(Activity host) throws PackageManager.NameNotFoundException {
        return host.getPackageManager().getPackageInfo(host.getPackageName(), flags());
    }
    static File file(Activity host) {
        return new File(host.getCacheDir(),"cheems-updates/update.apk");
    }
    static boolean unmetered(Activity host) {
        try {
            android.net.ConnectivityManager manager = host.getSystemService(android.net.ConnectivityManager.class);
            return manager != null && manager.getActiveNetwork() != null && !manager.isActiveNetworkMetered();
        } catch (RuntimeException unavailable) {
            return false;
        }
    }

    // Do not discard a newer download if the user cancelled Android's installer.
    static void cleanInstalled(Activity host) {
        try {
            File apk = file(host);
            if (!apk.isFile() || !apk.getCanonicalFile().equals(
                    new File(host.getCacheDir().getCanonicalFile(),"cheems-updates/update.apk"))) return;
            PackageInfo saved = host.getPackageManager().getPackageArchiveInfo(apk.getAbsolutePath(),flags());
            PackageInfo installed = current(host);
            if (saved != null && installed.packageName.equals(saved.packageName)
                    && version(saved)<=version(installed) && Arrays.equals(signers(saved),signers(installed))) {
                apk.delete();
            }
        } catch (Exception ignored) {
            // Cache housekeeping must not block offline startup.
        }
    }

    static File check(Activity host, Number code, String digest) throws Exception {
        File apk = file(host);
        File expected = new File(host.getCacheDir().getCanonicalFile(),"cheems-updates/update.apk");
        if (!apk.isFile() || !expected.equals(apk.getCanonicalFile()) || digest == null || code == null)
            throw new IOException("Missing update");
        try (var stream = new java.io.FileInputStream(apk)) {
            if (!digest.equals(RuntimeStore.checksum(stream))) throw new IOException("APK digest mismatch");
        }
        PackageInfo next = host.getPackageManager().getPackageArchiveInfo(apk.getAbsolutePath(),flags());
        PackageInfo installed = current(host);
        if (next == null || !installed.packageName.equals(next.packageName)
                || version(next)!=code.longValue() || version(next)<=version(installed)
                || signers(next)==null || signers(next).length!=1
                || !Arrays.equals(signers(installed),signers(next))) throw new IOException("Invalid upgrade");
        return apk;
    }
    static String open(Activity host, File apk) {
        if (!host.getPackageManager().canRequestPackageInstalls()) {
            host.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:"+host.getPackageName())));
            return "permission";
        }
        Uri uri = FileProvider.getUriForFile(host,host.getPackageName()+".updates",apk);
        Intent install = new Intent(Intent.ACTION_VIEW).setDataAndType(uri,"application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        host.startActivity(install);
        return "installer";
    }
}
