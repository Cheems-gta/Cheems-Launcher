package win.cheems.independent;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.ImageDecoder;
import android.os.Build;
import android.widget.ImageView;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;

/** Same source and center crop as LauncherScenery. Runs without a Flutter engine. */
final class LaunchBackdrop extends ImageView {
    private final String id;
    private int generation;

    LaunchBackdrop(Context context, String selection) {
        super(context);
        id = "coast".equals(selection) || "sunrise".equals(selection) || "custom".equals(selection)
                ? selection : "meadow";
        setScaleType(ScaleType.CENTER_CROP);
        setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);
        setBackgroundColor(0xffdce9dd);
    }

    @Override protected void onAttachedToWindow() {
        super.onAttachedToWindow();
        final int ticket = ++generation;
        final Context app = getContext().getApplicationContext();
        new Thread(() -> {
            Bitmap selected = read(app, id);
            if (selected == null && !"meadow".equals(id)) selected = read(app, "meadow");
            final Bitmap bitmap = selected;
            if (bitmap == null) return;
            new android.os.Handler(android.os.Looper.getMainLooper()).post(() -> {
                if (ticket == generation && isAttachedToWindow()) setImageBitmap(bitmap);
            });
        }, "CheemsBackdrop").start();
    }

    @Override protected void onDetachedFromWindow() {
        ++generation;
        setImageDrawable(null);
        super.onDetachedFromWindow();
    }

    private static int sample(int w, int h) {
        int divisor = 1;
        while ((long)(w / divisor) * (h / divisor) > 1600000L) divisor *= 2;
        return divisor;
    }

    private static Bitmap read(Context context, String id) {
        try {
            if (!"custom".equals(id)) {
                try (InputStream in = context.getAssets().open("flutter_assets/assets/scenery/" + id + ".webp")) {
                    return BitmapFactory.decodeStream(in);
                }
            }
            File photo = new File(context.getFilesDir(), "launcher-wallpaper.img");
            if (!photo.isFile() || photo.length() > 20L*1024*1024 || !photo.getCanonicalFile().equals(photo)) return null;
            if (Build.VERSION.SDK_INT >= 28) {
                return ImageDecoder.decodeBitmap(ImageDecoder.createSource(photo), (decoder, info, source) -> {
                    decoder.setTargetSampleSize(sample(info.getSize().getWidth(),info.getSize().getHeight()));
                });
            }
            BitmapFactory.Options options = new BitmapFactory.Options();
            options.inJustDecodeBounds = true;
            BitmapFactory.decodeFile(photo.getPath(), options);
            if (options.outWidth < 1 || options.outHeight < 1) return null;
            options.inSampleSize = sample(options.outWidth, options.outHeight);
            options.inJustDecodeBounds = false;
            return BitmapFactory.decodeFile(photo.getPath(), options);
        } catch (IOException | RuntimeException | OutOfMemoryError unavailable) {
            return null;
        }
    }
}
