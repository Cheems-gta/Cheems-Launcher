package win.cheems.independent;

import android.app.Activity;
import android.os.Bundle;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.SurfaceView;

import java.util.concurrent.CompletableFuture;

public final class RuntimeSurfaceActivity extends Activity {
    final CompletableFuture<Surface> ready = new CompletableFuture<>();

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        SurfaceView view = new SurfaceView(this);
        view.getHolder().addCallback(new SurfaceHolder.Callback() {
            @Override public void surfaceCreated(SurfaceHolder holder) {
                ready.complete(holder.getSurface());
            }

            @Override public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) { }

            @Override public void surfaceDestroyed(SurfaceHolder holder) {
                ready.completeExceptionally(new IllegalStateException("Android surface destroyed"));
            }
        });
        setContentView(view);
    }
}
