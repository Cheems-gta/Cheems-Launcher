package win.cheems.independent;

/**
 * 1.12.2 GuiSlot selects on mouse down, then polls the held button for drags.
 * Never press a row just to scroll. Keep the cursor inside the original list,
 * even if the finger ends on the footer or above the top of the viewport.
 */
final class MenuSwipe {
    interface Sink { void send(int kind, int code, float x, float y); }
    static final int POSITION = 2, RELEASE = 5, WHEEL = 7, PRESS = 8;
    private enum Phase { IDLE, PENDING, SCROLL, DRAG }
    private Phase phase = Phase.IDLE;
    private final Sink sink;
    private final int slop;
    private float startX, startY, lastY, step, remainder;

    MenuSwipe(int slop, Sink sink) {
        this.slop = Math.max(1, slop);
        this.sink = sink;
    }

    boolean active() { return phase != Phase.IDLE; }

    void down(float x, float y, int height) {
        cancel();
        startX = x;
        startY = lastY = y;
        step = Math.max(8f, height / 36f);
        remainder = 0;
        phase = Phase.PENDING;
        sink.send(POSITION, 0, x, y);
    }

    void hold() {
        if (phase != Phase.PENDING) return;
        phase = Phase.DRAG;
        sink.send(PRESS, 0, startX, startY);
    }

    void move(float x, float y) {
        if (phase == Phase.PENDING) {
            float dx = Math.abs(x - startX), dy = Math.abs(y - startY);
            if (Math.max(dx, dy) < slop) return;
            if (dy > dx) {
                phase = Phase.SCROLL;
                // One tick on crossing the threshold, then accumulate fractional motion.
                lastY = startY + Math.copySign(slop, y - startY);
                remainder = Math.copySign(step, y - startY);
            } else {
                hold(); // Horizontal sliders keep their mouse drag.
            }
        }
        if (phase == Phase.DRAG) {
            sink.send(POSITION, 0, x, y);
        } else if (phase == Phase.SCROLL) {
            remainder += y - lastY;
            lastY = y;
            int ticks = (int)(remainder / step);
            remainder -= ticks * step;
            // Legacy lists use only the sign of each event. A large delta alone
            // would move one notch on a fast swipe. Code 1 restricts this to menus.
            for (int i = 0; i < Math.min(40, Math.abs(ticks)); i++)
                sink.send(WHEEL, 1, Integer.signum(ticks), 0);
        }
    }

    void up(float x, float y) {
        move(x, y); // A fast flick can have no intermediate ACTION_MOVE.
        hold(); // A stationary gesture is a click only after release.
        cancel();
    }

    void cancel() {
        if (phase == Phase.DRAG) sink.send(RELEASE, 0, 0, 0);
        phase = Phase.IDLE;
    }
}
