package win.cheems.independent;

import android.app.Activity;
import android.app.AlertDialog;
import android.text.InputFilter;
import android.view.WindowManager;
import android.view.inputmethod.EditorInfo;
import android.widget.EditText;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.drawable.GradientDrawable;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceView;
import android.view.View;
import android.view.ViewConfiguration;
import android.widget.FrameLayout;
import android.widget.TextView;
import android.widget.ImageButton;
import android.os.SystemClock;

/** Sends button transitions and pointer motion into the game's GLFW event loop. */
final class GameControls {
    private static native boolean isGrabbed();
    private static native long frameSize();
    private Hotbar bar = new Hotbar();
    private final java.io.File options;
    private int heldSlot = -1, slotPointer = -1;
    private final java.util.Map<TextView,Integer> owners = new java.util.HashMap<>();
    static native void send(int kind, int code, float x, float y);
    private static final int KEY = 0, BUTTON = 1, ABSOLUTE = 2, RELATIVE = 3, RESET = 4, MENU_RELEASE = 5, MENU_DOWN = 8, CHARACTER = 9;
    private final Activity activity;
    private final FrameLayout overlay;
    private float lastX, lastY;
    private int pointer = -1;
    private final MenuSwipe menuSwipe;
    private final Runnable holdMenu = this::holdMenu;
    private Stick stick;
    private AlertDialog keyboard;
    private ImageButton menuToggle;
    private long inventoryUntil;
    private boolean grabbed, menuExpanded;
    private final java.util.Map<TextView, String[]> gameplay = new java.util.LinkedHashMap<>();
    private final Runnable updateMode = new Runnable() {
        @Override public void run() {
            if (!overlay.isAttachedToWindow() || activity.isFinishing() || activity.isDestroyed()) return;
            boolean current = isGrabbed();
            if (current != grabbed) {
                if (current) cancelSwipe();
                grabbed = current;
                // Opening the bag from gameplay keeps the classic action keys.
                // Other menus still need an unobstructed touch surface.
                menuExpanded = !current && SystemClock.uptimeMillis() < inventoryUntil;
                inventoryUntil = 0;
                if (menuExpanded) {
                    stick.stop();
                    for (var binding : gameplay.entrySet())
                        if (owners.containsKey(binding.getKey())) releaseButton(binding.getKey(), binding.getValue());
                }
                applyVisibility();
            }
            overlay.postDelayed(this, 100);
        }
    };
    private final java.util.List<TextView> buttons = new java.util.ArrayList<>();

    private final java.util.Map<String, Integer> pressed = new java.util.HashMap<>();

    GameControls(Activity activity, FrameLayout overlay, SurfaceView game, String layout, String directory) {
        this.options = new java.io.File(directory, "options.txt");
        this.activity = activity;
        this.overlay = overlay;
        menuSwipe = activity.getIntent().getBooleanExtra("legacyListSwipes", false)
                ? new MenuSwipe(ViewConfiguration.get(activity).getScaledTouchSlop(), GameControls::send) : null;
        game.setOnTouchListener((view, event) -> look(event));
        overlay.setMotionEventSplittingEnabled(true);
        overlay.post(() -> {
            if (activity.isDestroyed()) return;
            int unit = Math.round(Math.min(overlay.getHeight() * .11f, overlay.getWidth() * .072f));
            float sx=.17f, sy=.73f, scale=1;
            try {
                org.json.JSONObject doc = layout.startsWith("{") ? new org.json.JSONObject(layout) : null;
                org.json.JSONArray controls = doc==null ? new org.json.JSONArray(layout) : doc.getJSONArray("buttons");
                if (doc!=null) {
                    org.json.JSONObject saved = doc.getJSONObject("stick");
                    sx = (float)saved.getDouble("x");
                    sy = (float)saved.getDouble("y");
                    scale = (float)saved.getDouble("size");
                }
                for (int i = 0; i < controls.length(); i++) {
                    org.json.JSONObject item = controls.getJSONObject(i);
                    key(item.getString("label"), item.getString("action").split("[+]"),
                            (float)item.getDouble("x"), (float)item.getDouble("y"),
                            Math.round(unit * (float)item.optDouble("width",item.getDouble("size"))),
                            Math.round(unit * (float)item.getDouble("size")), (float)item.optDouble("opacity",1));
                }
            } catch (org.json.JSONException invalid) {
                android.widget.Toast.makeText(activity, "按键布局无法读取，请回设置重置", 1).show();
            }
            stick = new Stick();
            place(stick, sx, sy, Math.round(scale*Math.min(overlay.getHeight() * .32f, overlay.getWidth() * .18f)));
            // Split touch dispatch keeps the stick and camera active during a slot gesture.
            View hotbar = new View(activity);
            hotbar.setOnTouchListener(this::selectSlot);
            overlay.addView(hotbar, new FrameLayout.LayoutParams(-1,-1));
            menuToggle = new ImageButton(activity);
            menuToggle.setImageResource(activity.getApplicationInfo().icon);
            menuToggle.setScaleType(android.widget.ImageView.ScaleType.FIT_CENTER);
            GradientDrawable border = new GradientDrawable();
            border.setColor(0xb827574e);
            border.setStroke(Math.max(1, unit/40), 0xff94c7b4);
            border.setCornerRadius(unit * .30f);
            menuToggle.setBackground(border);
            int inset = Math.max(2, unit/12);
            menuToggle.setPadding(inset,inset,inset,inset);
            menuToggle.setOnClickListener(v -> {
                menuExpanded = !menuExpanded;
                applyVisibility();
            });
            place(menuToggle, .915f, .082f, Math.round(.92f * unit));
            applyVisibility();
            updateMode.run();
        });
    }

    void detach() {
        cancelSwipe();
        overlay.removeCallbacks(updateMode);
    }

    private boolean selectSlot(View view, MotionEvent event) {
        int action=event.getActionMasked();
        if (ends(event,slotPointer)) {
            slotPointer = heldSlot = -1;
            return true;
        }
        if (!grabbed || !isGrabbed()) return false;
        if (action!=MotionEvent.ACTION_DOWN && action!=MotionEvent.ACTION_MOVE) return true;
        int index = action==MotionEvent.ACTION_DOWN ? 0 : event.findPointerIndex(slotPointer);
        if (index<0) return true;
        long size=frameSize();
        int key=bar.key((int)(size>>>32),(int)size,view.getWidth(),view.getHeight(),event.getX(index),event.getY(index));
        if (action==MotionEvent.ACTION_DOWN) heldSlot=-1;
        if (key<0) return action!=MotionEvent.ACTION_DOWN;
        slotPointer = event.getPointerId(index);
        if (heldSlot!=key) {
            send(KEY,key,1,0);
            send(KEY,key,0,0);
            heldSlot=key;
        }
        return true;
    }

    private static boolean ends(MotionEvent event, int owner) {
        int action=event.getActionMasked();
        return action==MotionEvent.ACTION_CANCEL || action==MotionEvent.ACTION_UP ||
            (action==MotionEvent.ACTION_POINTER_UP && event.getPointerId(event.getActionIndex())==owner);
    }

    private void applyVisibility() {
        slotPointer = heldSlot = -1;
        if (grabbed) {
            new Thread(() -> {
                Hotbar settings = Hotbar.read(options);
                overlay.post(() -> bar=settings);
            }, "CheemsHotbar").start();
        }
        boolean show = grabbed || menuExpanded;
        menuToggle.setVisibility(grabbed ? View.INVISIBLE : View.VISIBLE);
        menuToggle.setContentDescription(menuExpanded ? "收起" : "按键");
        // Release only hidden bindings. RESET would also take focus away from
        // the newly opened inventory or interrupt a menu pointer gesture.
        for (var entry : gameplay.entrySet()) {
            TextView view = entry.getKey();
            if (!show && owners.containsKey(view)) releaseButton(view, entry.getValue());
            view.setVisibility(show ? View.VISIBLE : View.INVISIBLE);
        }
        if (!show) stick.stop();
        stick.setVisibility(show ? View.VISIBLE : View.INVISIBLE);
    }

    private void place(View view, float x, float y, int size) {
        place(view,x,y,size,size);
    }

    private void place(View view,float x,float y,int width,int size) {
        FrameLayout.LayoutParams params = new FrameLayout.LayoutParams(width, size);
        params.leftMargin = Math.max(0, Math.min(overlay.getWidth()-width, Math.round(x * overlay.getWidth()) - width/2));
        params.topMargin = Math.max(0, Math.min(overlay.getHeight()-size, Math.round(y * overlay.getHeight()) - size/2));
        overlay.addView(view, params);
    }

    private void changeBinding(String key, boolean down) {
        if (key.equals("SCROLL_UP") || key.equals("SCROLL_DOWN")) {
            if (down) send(7, 0, key.equals("SCROLL_UP") ? 1 : -1, 0);
            return;
        }
        int before = pressed.getOrDefault(key, 0);
        int after = down ? before + 1 : Math.max(0, before - 1);
        if (after == 0) pressed.remove(key); else pressed.put(key, after);
        if ((before == 0) == (after == 0)) return;
        if (key.startsWith("MOUSE_")) {
            send(BUTTON, key.equals("MOUSE_LEFT") ? 0 : 1, down ? 1 : 0, 0);
            return;
        }
        int code;
        switch (key) {
            case "SPACE": code = 32; break;
            case "ESC": case "ESCAPE": code = 256; break;
            case "ENTER": code = 257; break;
            case "TAB": code = 258; break;
            case "BACKSPACE": code = 259; break;
            case "SHIFT": code = 340; break;
            case "CTRL": code = 341; break;
            case "ALT": code = 342; break;
            default: if (key.length() != 1) return; code = key.charAt(0);
        }
        send(KEY, code, down ? 1 : 0, 0);
    }

    private void openKeyboard() {
        if (keyboard != null || activity.isFinishing() || activity.isDestroyed()) return;
        EditText input = new EditText(activity);
        input.setSingleLine(true);
        input.setHint("写入游戏当前输入框");
        input.setFilters(new InputFilter[]{new InputFilter.LengthFilter(128)});
        input.setImeOptions(EditorInfo.IME_ACTION_DONE | EditorInfo.IME_FLAG_NO_EXTRACT_UI);
        input.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO);
        AlertDialog dialog = new AlertDialog.Builder(activity)
                .setTitle("键盘输入").setView(input)
                .setNegativeButton("取消", null)
                .setPositiveButton("写入", (d, which) -> {
                    // Never submit a command or press Enter on behalf of the player.
                    input.getText().toString().codePoints()
                            .filter(c -> !Character.isISOControl(c) && (c < 0xd800 || c > 0xdfff))
                            .forEach(c -> send(CHARACTER, c, 0, 0));
                }).create();
        keyboard = dialog;
        dialog.setOnDismissListener(d -> keyboard = null);
        input.setOnEditorActionListener((field, action, event) -> {
            if (action != EditorInfo.IME_ACTION_DONE) return false;
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).performClick();
            return true;
        });
        dialog.getWindow().setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_VISIBLE
                | WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        input.requestFocus();
        dialog.show();
    }

    private TextView styledButton(String label, int size) {
        TextView view = new TextView(activity);
        GradientDrawable background = new GradientDrawable();
        background.setColor(0xb827574e);
        background.setStroke(Math.max(1, Math.round(size*.025f)), 0xff94c7b4);
        background.setCornerRadius(size * .35f);
        view.setBackground(background);
        view.setTextColor(0xfff5fff9);
        view.setText(label);
        view.setSingleLine(true);
        view.setIncludeFontPadding(false);
        view.setAutoSizeTextTypeUniformWithConfiguration(6, Math.max(7, size/3), 1,
                android.util.TypedValue.COMPLEX_UNIT_PX);
        view.setGravity(Gravity.CENTER);
        return view;
    }

    private void releaseButton(TextView view, String[] keys) {
        if (owners.remove(view)==null) return;
        for (int i = keys.length - 1; i >= 0; i--) changeBinding(keys[i], false);
        view.setPressed(false);
        ((GradientDrawable) view.getBackground()).setColor(0xb827574e);
    }

    private void key(String label, String[] keys, float x, float y, int width, int size, float opacity) {
        TextView view = styledButton(label, size);
        view.setAlpha(opacity);
        buttons.add(view);
        if (keys.length == 1 && keys[0].equals("KEYBOARD")) {
            view.setOnClickListener(v -> openKeyboard());
        } else {
            if (keys.length != 1 || !(keys[0].equals("ESC") || keys[0].equals("ESCAPE")
                    || keys[0].equals("ENTER") || keys[0].equals("BACKSPACE") || keys[0].equals("TAB"))) {
                gameplay.put(view, keys);
            }
            view.setOnTouchListener((v, event) -> {
                int action = event.getActionMasked();
                if (action == MotionEvent.ACTION_DOWN && !owners.containsKey(view)) {
                    owners.put(view,event.getPointerId(0));
                    if (grabbed && keys.length == 1 && keys[0].equals("E"))
                        inventoryUntil = SystemClock.uptimeMillis() + 1000;
                    v.setPressed(true);
                    ((GradientDrawable) v.getBackground()).setColor(0xeb538575);
                    for (String key : keys) changeBinding(key, true);
                } else if (ends(event,owners.getOrDefault(view,-1))) {
                    releaseButton(view, keys);
                }
                return true;
            });
        }
        place(view, x, y, width, size);
    }

    private void holdMenu() {
        if (isGrabbed()) cancelSwipe();
        else menuSwipe.hold();
    }

    private void cancelSwipe() {
        overlay.removeCallbacks(holdMenu);
        if (menuSwipe != null && menuSwipe.active()) {
            menuSwipe.cancel();
            pointer = -1;
        }
    }

    private boolean look(MotionEvent event) {
        int action = event.getActionMasked();
        if (action == MotionEvent.ACTION_DOWN) {
            cancelSwipe();
            pointer = event.getPointerId(0);
            lastX = event.getX();
            lastY = event.getY();
            if (menuSwipe != null && !menuExpanded && !isGrabbed()) {
                menuSwipe.down(lastX, lastY, overlay.getHeight());
                overlay.postDelayed(holdMenu, ViewConfiguration.getLongPressTimeout());
            } else {
                send(MENU_DOWN, 0, lastX, lastY);
            }
        } else if (menuSwipe != null && menuSwipe.active()) {
            int index = event.findPointerIndex(pointer);
            if (action == MotionEvent.ACTION_CANCEL || index < 0 || isGrabbed()) {
                cancelSwipe();
            } else if (action == MotionEvent.ACTION_MOVE || action == MotionEvent.ACTION_UP ||
                    (action == MotionEvent.ACTION_POINTER_UP && event.getActionIndex() == index)) {
                for (int i = 0; i < event.getHistorySize(); i++)
                    menuSwipe.move(event.getHistoricalX(index, i), event.getHistoricalY(index, i));
                if (action == MotionEvent.ACTION_MOVE) {
                    menuSwipe.move(event.getX(index), event.getY(index));
                } else {
                    overlay.removeCallbacks(holdMenu);
                    menuSwipe.up(event.getX(index), event.getY(index));
                    pointer = -1;
                }
            }
        } else if (action == MotionEvent.ACTION_MOVE) {
            int index = event.findPointerIndex(pointer);
            if (index < 0) return true;
            float x = event.getX(index), y = event.getY(index);
            send(ABSOLUTE, 0, x, y);
            send(RELATIVE, 0, x - lastX, y - lastY);
            lastX = x;
            lastY = y;
        } else if (action == MotionEvent.ACTION_CANCEL || action == MotionEvent.ACTION_UP ||
                (action == MotionEvent.ACTION_POINTER_UP && event.getPointerId(event.getActionIndex()) == pointer)) {
            send(MENU_RELEASE, 0, 0, 0);
            pointer = -1;
        }
        return true;
    }

    void release() {
        cancelSwipe();
        inventoryUntil = 0;
        heldSlot=-1;
        pointer = -1;
        pressed.clear();
        owners.clear();
        slotPointer=-1;
        for (TextView button : buttons) {
            button.setPressed(false);
            ((GradientDrawable) button.getBackground()).setColor(0xb827574e);
        }
        if (stick != null) {
            stick.owner=-1;
            java.util.Arrays.fill(stick.down, false);
            stick.x = stick.y = 0;
            stick.invalidate();
        }
        send(RESET, 0, 0, 0);
    }

    private final class Stick extends View {
        final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        final String[] keys = {"A","D","W","S"};
        int owner=-1;
        final boolean[] down = new boolean[4];
        float x, y;
        Stick() { super(activity); setContentDescription("移动摇杆"); }
        void stop() {
            owner=-1;
            for (int i = 0; i < keys.length; i++) {
                if (down[i]) changeBinding(keys[i],false);
                down[i] = false;
            }
            x = y = 0;
            invalidate();
        }
        @Override public boolean onTouchEvent(MotionEvent e) {
            if (getVisibility() != View.VISIBLE) return false;
            float radius = getWidth() / 2f;
            if (e.getActionMasked()==MotionEvent.ACTION_DOWN) owner=e.getPointerId(0);
            int iOwner=e.findPointerIndex(owner);
            if (ends(e,owner) || iOwner<0 || radius<=0) {
                stop();
                return true;
            } else {
                x = (e.getX(iOwner) - radius) / radius;
                y = (e.getY(iOwner) - radius) / radius;
                float scale = Math.max(1, (float)Math.hypot(x,y));
                x /= scale;
                y /= scale;
            }
            boolean[] active = {x < -.25f, x > .25f, y < -.25f, y > .25f};
            for (int i = 0; i < keys.length; i++) {
                if (active[i] != down[i]) changeBinding(keys[i],active[i]);
                down[i] = active[i];
            }
            invalidate();
            return true;
        }
        @Override protected void onDraw(Canvas c) {
            float radius = getWidth() / 2f;
            paint.setColor(0x88406d60);
            c.drawCircle(radius, radius, radius, paint);
            paint.setColor(0xdd83b4a3);
            c.drawCircle(radius + x*radius*.6f, radius + y*radius*.6f, radius*.35f, paint);
        }
    }
}
