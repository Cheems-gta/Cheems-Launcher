package win.cheems.independent;

import java.util.ArrayList;
import java.util.List;

public final class MenuSwipeCheck {
    private record Event(int kind, int code, float x, float y) {}
    private static final List<Event> events = new ArrayList<>();
    private static final MenuSwipe gesture = new MenuSwipe(10, (k,c,x,y) -> events.add(new Event(k,c,x,y)));

    private static void start() {
        assert !gesture.active();
        events.clear();
        gesture.down(510, 400, 720);
        assert events.equals(List.of(new Event(2,0,510,400)));
    }

    private static void scroll(int count, int direction) {
        assert !gesture.active();
        assert events.size() == count + 1 : events;
        for (int i = 1; i < events.size(); ++i)
            assert events.get(i).equals(new Event(7,1,direction,0));
    }

    public static void main(String[] args) {
        start();
        gesture.move(515,405);
        gesture.up(517,396);
        assert events.equals(List.of(new Event(2,0,510,400),new Event(8,0,510,400),new Event(5,0,0,0)));
        start();
        gesture.up(511,190); // no move callbacks
        scroll(11,-1);
        start();
        for (int y=399; y>=190; y--) gesture.move(507,y);
        gesture.hold(); // timer cannot select a row mid-scroll
        gesture.up(507,190);
        scroll(11,-1);
        start();
        gesture.move(510,411);
        gesture.up(510,489);
        scroll(4,1);
        start();
        gesture.move(510,370);
        gesture.move(510,390);
        gesture.up(510,410);
        assert events.size()==5;
        assert events.get(1).x==-1 && events.get(2).x==-1 && events.get(3).x==1 && events.get(4).x==1;
        start();
        gesture.cancel();
        gesture.hold();
        assert events.size()==1 && !gesture.active();
        start();
        gesture.move(530,401);
        gesture.up(600,460);
        assert events.equals(List.of(new Event(2,0,510,400),new Event(8,0,510,400),
                new Event(2,0,530,401),new Event(2,0,600,460),new Event(5,0,0,0)));
        start();
        gesture.hold();
        gesture.move(510,180);
        gesture.cancel();
        gesture.cancel();
        assert events.equals(List.of(new Event(2,0,510,400),new Event(8,0,510,400),
                new Event(2,0,510,180),new Event(5,0,0,0)));
        for (int i=0; i<100; i++) {
            start();
            gesture.up(510,250);
            scroll(8,-1);
        }
    }
}
