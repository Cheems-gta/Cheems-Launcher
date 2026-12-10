package win.cheems.independent;

import android.graphics.Canvas;
import android.graphics.Paint;

/** A small perspective scene for exercising the touch controls on Android. */
final class PracticeScene {
    private static final int GRID_LIMIT = 20;
    private static final float NEAR = .15f;
    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    float yaw, pitch;
    float x, z;

    void look(float dx, float dy, float screenHeight) {
        yaw = (yaw + dx * 2 / screenHeight) % ((float) Math.PI * 2);
        pitch = Math.max(-.38f, Math.min(.38f, pitch + dy / screenHeight));
    }

    void move(float sideways, float forward, float step) {
        float sin = (float) Math.sin(yaw);
        float cos = (float) Math.cos(yaw);
        x = clampPosition(x + (sideways * cos + forward * sin) * step);
        z = clampPosition(z + (forward * cos - sideways * sin) * step);
    }

    private float clampPosition(float position) {
        return Math.max(2 - GRID_LIMIT, Math.min(GRID_LIMIT - 2, position));
    }

    void draw(Canvas canvas, float width, float height, float lift, boolean lit, boolean attacking) {
        float horizon = height * (.46f - pitch);
        float focal = height * .72f;
        float eye = 1.55f + lift;
        canvas.drawColor(lit ? 0xff8db7ae : 0xff567b83);
        paint.setColor(lit ? 0xff406d59 : 0xff294c43);
        canvas.drawRect(0, horizon, width, height, paint);
        float cos = (float) Math.cos(yaw);
        float sin = (float) Math.sin(yaw);
        canvas.save();
        canvas.clipRect(0, horizon, width, height);
        for (int coordinate = -GRID_LIMIT; coordinate <= GRID_LIMIT; coordinate += 2) {
            paint.setColor(coordinate == 0 ? 0xff8cb8a5 : 0x667c9e93);
            gridLine(canvas, coordinate, -GRID_LIMIT, coordinate, GRID_LIMIT,
                    cos, sin, width / 2, horizon, focal, eye);
            gridLine(canvas, -GRID_LIMIT, coordinate, GRID_LIMIT, coordinate,
                    cos, sin, width / 2, horizon, focal, eye);
        }
        canvas.restore();

        float centerX = width / 2;
        float centerY = height / 2;
        float crosshair = height * .015f;
        paint.setColor(attacking ? 0xffffc76a : 0xfff5fff9);
        paint.setStrokeWidth(Math.max(1, height * .003f));
        canvas.drawLine(centerX - crosshair, centerY, centerX + crosshair, centerY, paint);
        canvas.drawLine(centerX, centerY - crosshair, centerX, centerY + crosshair, paint);
    }

    private void gridLine(Canvas canvas, float x1, float z1, float x2, float z2,
                          float cos, float sin, float center, float horizon, float focal, float eye) {
        float side1 = (x1 - x) * cos - (z1 - z) * sin;
        float side2 = (x2 - x) * cos - (z2 - z) * sin;
        float depth1 = (x1 - x) * sin + (z1 - z) * cos;
        float depth2 = (x2 - x) * sin + (z2 - z) * cos;
        if (depth1 < NEAR && depth2 < NEAR) return;
        if (depth1 < NEAR) {
            side1 += (side2 - side1) * (NEAR - depth1) / (depth2 - depth1);
            depth1 = NEAR;
        } else if (depth2 < NEAR) {
            side2 += (side1 - side2) * (NEAR - depth2) / (depth1 - depth2);
            depth2 = NEAR;
        }
        paint.setStrokeWidth(1);
        canvas.drawLine(center + side1 * focal / depth1, horizon + eye * focal / depth1,
                center + side2 * focal / depth2, horizon + eye * focal / depth2, paint);
    }
}
