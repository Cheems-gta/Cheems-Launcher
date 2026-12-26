package win.cheems.independent;
import android.app.Activity;
import android.os.Bundle;
import android.net.*;
import android.view.*;
import java.util.concurrent.*;
import java.io.*;
import java.nio.ByteBuffer;

public class Probe extends Activity {
    TouchSession session;
    View game;
    CountDownLatch ready=new CountDownLatch(1), lost=new CountDownLatch(1);
    public void onCreate(Bundle state) {
        super.onCreate(state);
        game=new View(this);
        setContentView(game);
        session=TouchSession.start(this,active -> { if(active)ready.countDown();else lost.countDown(); });
        game.postDelayed(()->new Thread(this::probe).start(),1500);
    }
    void event(int action, int... ids) {
        MotionEvent.PointerProperties[] p=new MotionEvent.PointerProperties[ids.length];
        MotionEvent.PointerCoords[] c=new MotionEvent.PointerCoords[ids.length];
        int[] origin=new int[2];game.getLocationInWindow(origin);
        for(int i=0;i<ids.length;i++) {
            p[i]=new MotionEvent.PointerProperties();p[i].id=ids[i];p[i].toolType=1;
            c[i]=new MotionEvent.PointerCoords();
            c[i].x=origin[0]+game.getWidth()*(ids[i]==8?.25f:.75f);
            c[i].y=origin[1]+game.getHeight()*.5f;
        }
        MotionEvent ev=MotionEvent.obtain(1,2,action,ids.length,p,c,0,0,1,1,0,0,4098,0);
        session.dispatch(ev,game); ev.recycle();
    }
    void require(boolean value) { if (!value) throw new AssertionError(); }
    void probe() {
        try(LocalSocket socket=new LocalSocket()) {
            require(session!=null);
            socket.connect(new LocalSocketAddress(android.system.Os.getenv("TOUCH_CONTROLLER_PROXY_SOCKET")));
            socket.setSoTimeout(5000);
            socket.getOutputStream().write(new byte[]{4,0,0,0,10});
            require(ready.await(5,TimeUnit.SECONDS));
            runOnUiThread(()->{
                event(0,8);event(261,8,3);event(2,3,8);event(6,3,8);event(1,8);
                event(0,8);event(3,8);event(0,3);session.reset();event(2,3);event(0,8);event(1,8);
            });
            DataInputStream input=new DataInputStream(socket.getInputStream());
            int index=0;
            int[] expected={1,1,1,1,2,3,1,3,1,3,1,3};
            int[] ids={1,2,2,1,2,0,3,0,4,0,1,0};
            while(index<expected.length){
                byte[] packet=new byte[input.readUnsignedByte()];input.readFully(packet);
                ByteBuffer b=ByteBuffer.wrap(packet);
                int kind=b.getInt();
                if(kind>3)continue;
                require(kind==expected[index]);
                if(kind<3)require(b.getInt()==ids[index]);
                if(kind==1) {
                    float x=b.getFloat(),y=b.getFloat();
                    require(Math.abs(x-((ids[index]%2==0)?.75f:.25f))<.001 && Math.abs(y-.5f)<.001);
                }
                index++;
            }
            socket.shutdownOutput();
            require(lost.await(5,TimeUnit.SECONDS));
            android.util.Log.i("CheemsProbe","PASS 12 messages, reordered IDs, normalized positions, cancel, reset, disconnect");
        } catch(Throwable ex){android.util.Log.e("CheemsProbe","FAIL",ex);}
    }
}
