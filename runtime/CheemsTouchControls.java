package net.kdt.pojavlaunch;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.util.SparseArray;
import android.view.MotionEvent;
import android.view.PointerIcon;
import android.view.View;
import java.util.HashMap;
import org.lwjgl.glfw.CallbackBridge;

// First fixed-layout input overlay. Each finger owns its original action until release.
// GLFW codes are used rather than Android key codes.
final class CheemsTouchControls extends View {
    private static final int LOOK = -1, MENU = -2, IGNORE = -3, STICK = -4, LEFT = -10, RIGHT = -11;
    private static final int SCROLL_UP = -12, SCROLL_DOWN = -13, GROUP = -14;
    private static final int W = 87, A = 65, S = 83, D = 68, SPACE = 32, E = 69, ESC = 256, SHIFT = 340;
    private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final SparseArray<Finger> fingers = new SparseArray<>();
    private final HashMap<Integer,Integer> holds = new HashMap<>();
    private boolean lastGrab;
    private int stickMask;
    private final FclInputCore.DirectionOutput fclDirection = new FclInputCore.DirectionOutput();
    private float stickX, stickY;
    private static final int[] MOVE_KEYS = {87,68,83,65};
    private final boolean diagnostic;
    private static final class Button {
        final int code; final java.util.List<Integer> keys; final String label; final float x,y,size,relativeWidth,relativeHeight;
        final int[] style;
        int[] rockerStyle;
        String groupId="", visibility="ALWAYS";
        boolean groupVisible=true;
        java.util.List<String> groupBindings=java.util.Collections.emptyList();
        android.graphics.drawable.GradientDrawable normal,pressed;
        Button(int code,String label,float x,float y) {
            this(code,label,x,y,1);
        }
        Button(int code,String label,float x,float y,float size) {
            this(java.util.Collections.singletonList(code),label,x,y,size,FclButtonStyle.defaults(),0,0);
        }
        Button(java.util.List<Integer> keys,String label,float x,float y,float size,int[] style,float relativeWidth,float relativeHeight) {
            this.relativeWidth=relativeWidth;this.relativeHeight=relativeHeight;
            this.style=style;
            this.keys=java.util.Collections.unmodifiableList(new java.util.ArrayList<>(keys));
            this.code=keys.get(0); this.label=label; this.x=x; this.y=y; this.size=size;
        }
    }
    private static final Button[] DEFAULT_BUTTONS = {
        new Button(SHIFT,"蹲",.30f,.88f), new Button(SPACE,"跳",.92f,.77f),
        new Button(LEFT,"破坏",.92f,.43f), new Button(RIGHT,"放置",.80f,.77f),
        new Button(E,"背包",.92f,.16f), new Button(ESC,"暂停",.08f,.10f)
    };
    private Button[] buttons=DEFAULT_BUTTONS;
    private Button directionControl;
    private final HashMap<String,Boolean> groupVisibility=new HashMap<>();
    private final int[] defaultRockerStyle=FclRockerStyle.defaults();
    private final android.graphics.drawable.GradientDrawable rockerArea=new android.graphics.drawable.GradientDrawable();
    private final android.graphics.drawable.GradientDrawable rockerKnob=new android.graphics.drawable.GradientDrawable();
    static void validateLayout(String raw) { parseLayout(raw); }
    private static int keyCode(String key) {
        switch(key) {
            case "SCROLL_UP":return SCROLL_UP;
            case "SCROLL_DOWN":return SCROLL_DOWN;
            case "SPACE":return SPACE;
            case "ESC":case "ESCAPE":return ESC;
            case "SHIFT":return SHIFT;
            case "CTRL":return 341;
            case "ALT":return 342;
            case "TAB":return 258;
            case "ENTER":return 257;
            case "BACKSPACE":return 259;
            case "MOUSE_LEFT":return LEFT;
            case "MOUSE_RIGHT":return RIGHT;
            default:
                if(key.matches("[A-Z0-9]") && !"WASD".contains(key))return key.charAt(0);
                throw new IllegalArgumentException("Unsupported control key");
        }
    }
    private static java.util.List<Integer> parseKeys(String action) {
        String[] parts=action.split("\\+",-1);
        if(parts.length<1||parts.length>8)throw new IllegalArgumentException("Invalid key chord length");
        java.util.ArrayList<Integer> keys=new java.util.ArrayList<>();
        for(String part:parts) {
            int code=keyCode(part);
            if(keys.contains(code)||(parts.length>1&&(code==SCROLL_UP||code==SCROLL_DOWN)))
                throw new IllegalArgumentException("Invalid key chord");
            keys.add(code);
        }
        return keys;
    }
    private static boolean validGroupId(String id){return !id.isEmpty()&&id.length()<=80&&!id.contains(":");}
    private static Button[] parseLayout(String raw) {
        if(raw==null||raw.length()>24000)throw new IllegalArgumentException("Invalid layout");
        try {
            org.json.JSONArray items=new org.json.JSONArray(raw);
            if(items.length()>49)throw new IllegalArgumentException("Too many controls");
            Button[] parsed=new Button[items.length()];
            int directions=0;
            HashMap<String,Boolean> initialGroups=new HashMap<>();
            for(int i=0;i<items.length();i++){
                org.json.JSONObject item=items.getJSONObject(i);
                String mode=item.getString("mode");
                boolean direction="direction".equals(mode);
                if(!direction&&!"key".equals(mode))throw new IllegalArgumentException("Unsupported control mode");
                if(direction&&(++directions>1||!"WASD".equals(item.getString("action"))))throw new IllegalArgumentException("Invalid direction control");
                String label=item.getString("label");
                double x=item.getDouble("x"),y=item.getDouble("y"),size=item.getDouble("size");
                if(label.length()>48||!Double.isFinite(x)||!Double.isFinite(y)||!Double.isFinite(size)
                    ||x<0||x>1||y<0||y>1||size<.65||size>1.6)throw new IllegalArgumentException("Invalid control bounds");
                boolean hasExtent=item.has("fclWidth")||item.has("fclHeight");
                double rw=hasExtent?item.getDouble("fclWidth"):0,rh=hasExtent?item.getDouble("fclHeight"):0;
                if(hasExtent&&(!Double.isFinite(rw)||!Double.isFinite(rh)||rw<.001||rw>1||rh<.001||rh>1))
                    throw new IllegalArgumentException("Invalid imported dimensions");
                String action=item.getString("action");
                boolean groupOnly="GROUP".equals(action)&&!direction;
                parsed[i]=new Button(direction?java.util.Collections.singletonList(STICK):groupOnly?java.util.Collections.singletonList(GROUP):parseKeys(action),label,(float)x,(float)y,(float)size,
                    FclButtonStyle.parse(item.optJSONObject("fclStyle")),(float)rw,(float)rh);
                Button parsedButton=parsed[i];
                parsedButton.groupId=item.optString("groupId","");
                parsedButton.groupVisible=item.optBoolean("groupVisible",true);
                parsedButton.visibility=item.optString("visibility","ALWAYS");
                if(!parsedButton.visibility.equals("ALWAYS")&&!parsedButton.visibility.equals("IN_GAME")&&!parsedButton.visibility.equals("MENU"))
                    throw new IllegalArgumentException("Invalid visibility");
                if(!parsedButton.groupId.isEmpty()){
                    if(!validGroupId(parsedButton.groupId))throw new IllegalArgumentException("Invalid group id");
                    Boolean previous=initialGroups.put(parsedButton.groupId,parsedButton.groupVisible);
                    if(previous!=null&&previous!=parsedButton.groupVisible)throw new IllegalArgumentException("Conflicting group visibility");
                }
                org.json.JSONArray binds=item.optJSONArray("groupBindings");
                if(binds!=null){
                    if(binds.length()>16)throw new IllegalArgumentException("Too many group bindings");
                    java.util.ArrayList<String> values=new java.util.ArrayList<>();
                    for(int j=0;j<binds.length();j++){
                        String bind=binds.getString(j);
                        String[] parts=bind.split(":",-1);
                        if(parts.length>2||!validGroupId(parts[0])||(parts.length==2&&!parts[1].equals("show")&&!parts[1].equals("hide")))
                            throw new IllegalArgumentException("Invalid group binding");
                        values.add(bind);
                    }
                    parsedButton.groupBindings=values;
                }
                if(groupOnly&&parsedButton.groupBindings.isEmpty())throw new IllegalArgumentException("Missing group binding");
                if(direction)parsedButton.rockerStyle=FclRockerStyle.parse(item.optJSONObject("fclRockerStyle"));
            }
            if(items.length()-directions>48)throw new IllegalArgumentException("Too many buttons");
            return parsed;
        } catch(org.json.JSONException ex){throw new IllegalArgumentException("Invalid control layout",ex);}
    }
    void applyLayout(String raw){
        Button[] parsed=parseLayout(raw);
        releaseAll();
        directionControl=null;
        java.util.ArrayList<Button> keys=new java.util.ArrayList<>();
        groupVisibility.clear();
        for(Button b:parsed){
            if(!b.groupId.isEmpty())groupVisibility.put(b.groupId,b.groupVisible);
            if(b.code==STICK)directionControl=b;else keys.add(b);
        }
        buttons=keys.toArray(new Button[0]);invalidate();
    }
    private static final class Finger {
        final int code; float x,y; boolean moved;
        final float originX,originY;
        boolean dragging;
        FclInputCore.KeyOutput output;
        Button button;
        java.util.List<Integer> keys=java.util.Collections.emptyList();
        Finger(int code,float x,float y){originX=x;originY=y;this.code=code;this.x=x;this.y=y;}
    }
    CheemsTouchControls(Context context,boolean diagnostic){
        super(context);this.diagnostic=diagnostic;setFocusable(true);
        // No visible desktop pointer: taps target the actual game surface coordinates.
        setPointerIcon(PointerIcon.getSystemIcon(context, PointerIcon.TYPE_NULL));
    }
    @Override public PointerIcon onResolvePointerIcon(MotionEvent event, int pointerIndex) {
        return PointerIcon.getSystemIcon(getContext(), PointerIcon.TYPE_NULL);
    }
    private boolean grabbed(){return CallbackBridge.isGrabbing();}
    // FCL BaseInfoData visibility and parent group visibility jointly gate input/render.
    private boolean visible(Button b){return b==null||((b.groupId.isEmpty()||Boolean.TRUE.equals(groupVisibility.get(b.groupId)))&&
        (b.visibility.equals("ALWAYS")||(grabbed()?b.visibility.equals("IN_GAME"):b.visibility.equals("MENU"))));}
    boolean groupIsVisible(String group){return Boolean.TRUE.equals(groupVisibility.get(group));}
    private void applyGroupBindings(Button b){
        if(b.groupBindings.isEmpty())return;
        for(String bind:b.groupBindings){
            int sep=bind.indexOf(':');String id=sep<0?bind:bind.substring(0,sep);String mode=sep<0?"":bind.substring(sep+1);
            if(!groupVisibility.containsKey(id))continue;
            groupVisibility.put(id,mode.equals("show")||(!mode.equals("hide")&&!groupIsVisible(id)));
        }
        // A hidden control must release its own references, not other fingers' keys.
        for(int i=fingers.size()-1;i>=0;i--){
            Finger f=fingers.valueAt(i);
            if((f.code==STICK&&!visible(directionControl))||(f.button!=null&&!visible(f.button))){
                if(f.code==STICK)resetStick();else if(f.output!=null)f.output.set(f.keys,false);
                fingers.removeAt(i);
            }
        }
        invalidate();
    }
    private float radius(){return Math.min(getWidth()*.043f,getHeight()*.075f);}
    // FCL square direction geometry adapted to our existing circular touch view.
    float joystickCenterX(){float r=joystickRadius();return Math.max(r,Math.min(getWidth()-r,getWidth()*(directionControl==null?.15f:directionControl.x)));}
    float joystickCenterY(){float r=joystickRadius();return Math.max(r,Math.min(getHeight()-r,getHeight()*(directionControl==null?.75f:directionControl.y)));}
    float joystickRadius(){
        float r=Math.min(getWidth()*.09f,getHeight()*.18f);
        if(directionControl!=null){
            if(directionControl.relativeHeight>0)r=getHeight()*directionControl.relativeHeight/2;
            r*=directionControl.size;
        }
        return Math.min(r,Math.min(getWidth(),getHeight())/2f);
    }
    private void updateStick(float x,float y){
        float r=joystickRadius();
        if(r<=0){resetStick();return;}
        float dx=(x-joystickCenterX())/r,dy=(y-joystickCenterY())/r;
        double length=Math.hypot(dx,dy);
        float scale=(float)Math.max(1,length);
        stickX=dx/scale;stickY=dy/scale;
        int mask=0;
        // Hysteresis near the center prevents repeated press/release jitter.
        if(length >= (stickMask==0?.24:.17)){
            mask=fclDirection.update(dx,dy);
        } else {
            fclDirection.reset();
        }
        setStickMask(mask);
    }
    private void setStickMask(int next){
        for(int i=0;i<MOVE_KEYS.length;i++)if((stickMask&(1<<i))!=0&&(next&(1<<i))==0)release(MOVE_KEYS[i]);
        for(int i=0;i<MOVE_KEYS.length;i++)if((stickMask&(1<<i))==0&&(next&(1<<i))!=0)hold(MOVE_KEYS[i]);
        stickMask=next;
    }
    private void resetStick(){fclDirection.reset();setStickMask(0);stickX=stickY=0;}
    private RectF bounds(Button b){
        float r=radius()*b.size;
        float rx=b.relativeWidth>0?Math.min(getWidth()/2f,getWidth()*b.relativeWidth*b.size/2):r;
        float ry=b.relativeHeight>0?Math.min(getHeight()/2f,getHeight()*b.relativeHeight*b.size/2):r;
        float x=Math.max(rx,Math.min(getWidth()-rx,b.x*getWidth()));
        float y=Math.max(ry,Math.min(getHeight()-ry,b.y*getHeight()));
        return new RectF(x-rx,y-ry,x+rx,y+ry);
    }
    @Override protected void onDraw(Canvas canvas){
        super.onDraw(canvas);
        float cx=joystickCenterX(),cy=joystickCenterY(),stickRadius=joystickRadius();
        int[] rocker=directionControl==null||directionControl.rockerStyle==null?defaultRockerStyle:directionControl.rockerStyle;
        int diameter=Math.max(0,Math.round(stickRadius*2));
        if(diameter>0&&visible(directionControl)){
            int knob=FclRockerStyle.configure(getContext(),rockerArea,rockerKnob,diameter,rocker);
            float travel=Math.max(0,stickRadius-knob/2f);
            rockerArea.setBounds(Math.round(cx-stickRadius),Math.round(cy-stickRadius),Math.round(cx-stickRadius)+diameter,Math.round(cy-stickRadius)+diameter);
            int left=Math.round(cx+stickX*travel-knob/2f),top=Math.round(cy+stickY*travel-knob/2f);
            rockerKnob.setBounds(left,top,left+knob,top+knob);
            rockerArea.draw(canvas);rockerKnob.draw(canvas);
        }
        paint.setStyle(Paint.Style.FILL);
        for(Button b:buttons){
            if(!visible(b))continue;
            RectF r=bounds(b);
            boolean pressed=false;
            for(int i=0;i<fingers.size();i++)if(fingers.valueAt(i).button==b){pressed=true;break;}
            if(b.normal==null){
                b.normal=FclButtonStyle.drawable(getContext(),b.style,false);
                b.pressed=FclButtonStyle.drawable(getContext(),b.style,true);
            }
            android.graphics.drawable.GradientDrawable drawable=pressed?b.pressed:b.normal;
            drawable.setBounds(Math.round(r.left),Math.round(r.top),Math.round(r.right),Math.round(r.bottom));
            drawable.draw(canvas);
            paint.setColor(FclButtonStyle.textColor(b.style,pressed));paint.setTextAlign(Paint.Align.CENTER);
            paint.setTextSize(Math.min(r.height()*.8f,FclButtonStyle.textPixels(getContext(),b.style,pressed)));
            if(paint.measureText(b.label)>r.width()*.9f)paint.setTextSize(paint.getTextSize()*r.width()*.9f/paint.measureText(b.label));
            canvas.drawText(b.label,r.centerX(),r.centerY()-(paint.ascent()+paint.descent())/2,paint);
        }
        postInvalidateDelayed(100);
    }
    private void emit(int code,boolean down){
        if(code==LEFT||code==RIGHT)CallbackBridge.sendMouseButton(code==LEFT?0:1,down);
        else if(code>=0)CallbackBridge.sendKeyPress(code,0,down);
    }
    private void hold(int code){
        if(code<0&&code!=LEFT&&code!=RIGHT)return;
        int count=holds.containsKey(code)?holds.get(code):0;
        holds.put(code,count+1);if(count==0)emit(code,true);
    }
    private void release(int code){
        Integer count=holds.get(code);if(count==null)return;
        if(count<=1){holds.remove(code);emit(code,false);}else holds.put(code,count-1);
    }
    private int menuGeneration;
    private boolean menuHeld;
    private void menuButton(int action){
        final int generation=menuGeneration;
        FclInputCore.click(action,(pressed,delay) ->
            android.view.Choreographer.getInstance().postFrameCallbackDelayed(frame -> {
                if(generation!=menuGeneration)return;
                if(pressed){
                    if(!grabbed()&&!menuHeld){hold(LEFT);menuHeld=true;}
                }else if(menuHeld){release(LEFT);menuHeld=false;}
            },delay));
    }
    void releaseAll(){
        menuGeneration++;
        menuHeld=false;
        resetStick();
        for(int code:new java.util.ArrayList<>(holds.keySet()))emit(code,false);
        holds.clear();fingers.clear();invalidate();
    }
    private boolean hasPointer(int code){
        for(int i=0;i<fingers.size();i++)if(fingers.valueAt(i).code==code)return true;
        return false;
    }
    private void cursor(float x,float y){
        // Absolute direct-touch position, not an offset from a persistent pointer.
        float nx=Math.max(0,Math.min(1,x/Math.max(1,getWidth())));
        float ny=Math.max(0,Math.min(1,y/Math.max(1,getHeight())));
        CallbackBridge.sendCursorPos(nx*CallbackBridge.windowWidth,ny*CallbackBridge.windowHeight);
    }
    private void down(MotionEvent e,int i){
        float x=e.getX(i),y=e.getY(i);int code=IGNORE;
        Button selected=null;
        if(visible(directionControl)&&Math.hypot(x-joystickCenterX(),y-joystickCenterY())<=joystickRadius()){
            if(!hasPointer(STICK)){code=STICK;updateStick(x,y);}
            else {fingers.put(e.getPointerId(i),new Finger(IGNORE,x,y));return;}
        }else{
            for(int bi=buttons.length-1;bi>=0;bi--){
                Button b=buttons[bi];
                if(visible(b)&&bounds(b).contains(x,y)){code=b.code;selected=b;break;}
            }
            if(code==IGNORE){
                int mode=grabbed()?LOOK:MENU;
                if(!hasPointer(mode)){code=mode;if(mode==MENU){cursor(x,y);menuButton(MotionEvent.ACTION_DOWN);}}
            }
        }
        if (diagnostic) android.util.Log.i("CheemsProbe", "Overlay action=" + code + " local=" + x + "," + y + " grabbed=" + grabbed());
        Finger finger=new Finger(code,x,y);
        finger.button=selected;
        fingers.put(e.getPointerId(i),finger);
        if(code==SCROLL_UP || code==SCROLL_DOWN) {
            CallbackBridge.sendScroll(0,code==SCROLL_UP ? 1 : -1);
        } else if(selected!=null && code!=GROUP) {
            finger.keys=selected.keys;
            finger.output=new FclInputCore.KeyOutput((key,pressed)->{if(pressed)hold(key);else release(key);});
            finger.output.set(finger.keys,true);
        }
        if(selected!=null)applyGroupBindings(selected);
    }
    private void move(MotionEvent e){
        for(int i=0;i<e.getPointerCount();i++){
            Finger f=fingers.get(e.getPointerId(i));if(f==null)continue;
            float x=e.getX(i),y=e.getY(i);
            if(f.code==STICK){updateStick(x,y);}
            else if(f.code==LOOK){
                float dx=(x-f.x)*CallbackBridge.windowWidth/Math.max(1,getWidth());
                float dy=(y-f.y)*CallbackBridge.windowHeight/Math.max(1,getHeight());
                CallbackBridge.deltaX=dx;CallbackBridge.deltaY=dy;
                CallbackBridge.sendCursorPos(CallbackBridge.mouseX+dx,CallbackBridge.mouseY+dy);
            }else if(f.code==MENU){
                cursor(x,y);
            }
            f.x=x;f.y=y;
        }
    }
    private void up(MotionEvent e,int index){
        int id=e.getPointerId(index);
        Finger f=fingers.get(id);if(f==null)return;
        // Release at the actual lifted finger position for inventory dragging.
        if(f.code==MENU)cursor(e.getX(index),e.getY(index));
        if (diagnostic) android.util.Log.i("CheemsProbe", "Overlay release action=" + f.code);
        if(f.code==STICK)resetStick();
        else if(f.code==MENU)menuButton(MotionEvent.ACTION_UP);
        else if(f.output!=null)f.output.set(f.keys,false);
        fingers.remove(id);
    }
    @Override public boolean onTouchEvent(MotionEvent e){
        if (diagnostic && (e.getActionMasked() == MotionEvent.ACTION_DOWN || e.getActionMasked() == MotionEvent.ACTION_UP))
            android.util.Log.i("CheemsProbe", "Overlay received " + MotionEvent.actionToString(e.getActionMasked()));
        boolean now=grabbed();
        if(now!=lastGrab){releaseAll();lastGrab=now;}
        switch(e.getActionMasked()){
            case MotionEvent.ACTION_DOWN:if(fingers.size()>0)releaseAll();down(e,e.getActionIndex());break;
            case MotionEvent.ACTION_POINTER_DOWN:down(e,e.getActionIndex());break;
            case MotionEvent.ACTION_MOVE:move(e);break;
            case MotionEvent.ACTION_POINTER_UP:
            case MotionEvent.ACTION_UP:up(e,e.getActionIndex());break;
            case MotionEvent.ACTION_CANCEL:releaseAll();break;
        }
        invalidate();return true;
    }
    @Override protected void onDetachedFromWindow(){releaseAll();super.onDetachedFromWindow();}
}
