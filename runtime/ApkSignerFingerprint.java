import com.android.apksig.ApkVerifier;
import java.io.File;
import java.security.MessageDigest;
import java.util.HexFormat;

/** Emits the SHA-256 of the single certificate accepted by Android's APK verifier. */
final class ApkSignerFingerprint {
    public static void main(String[] args) throws Exception {
        if (args.length != 1) throw new IllegalArgumentException("Expected one APK path");
        ApkVerifier.Result result = new ApkVerifier.Builder(new File(args[0])).build().verify();
        if (!result.isVerified() || result.getSignerCertificates().size() != 1) {
            throw new IllegalStateException("Expected a verified APK with one signing certificate");
        }
        byte[] certificate = result.getSignerCertificates().get(0).getEncoded();
        byte[] digest = MessageDigest.getInstance("SHA-256").digest(certificate);
        System.out.println(HexFormat.of().formatHex(digest));
    }
}
