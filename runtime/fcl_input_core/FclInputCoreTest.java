package net.kdt.pojavlaunch;

import java.util.ArrayList;
import java.util.Arrays;

public class FclInputCoreTest {
    public static void main(String[] args) {
        FclInputCore.DirectionOutput dir = new FclInputCore.DirectionOutput();
        double[][] xy = {{0,-1},{1,-1},{1,0},{1,1},{0,1},{-1,1},{-1,0},{-1,-1}};
        int[] masks = {1,3,2,6,4,12,8,9};
        for (int i=0;i<xy.length;i++) {
            if (dir.update(xy[i][0],xy[i][1]) != masks[i]) throw new AssertionError("direction "+i);
        }
        if (dir.reset()!=0 || dir.update(0,-1)!=1 || dir.update(0,-1)!=1)
            throw new AssertionError("direction reset/repeat");
        ArrayList<String> events = new ArrayList<>();
        FclInputCore.KeyOutput keys = new FclInputCore.KeyOutput((code,down)->events.add(code+":"+down));
        keys.set(Arrays.asList(65,66),false);
        keys.set(Arrays.asList(65,66),true);
        keys.set(Arrays.asList(65,66),false);
        if (!events.equals(Arrays.asList("65:true","66:true","65:false","66:false")))
            throw new AssertionError(events);
        events.clear();
        FclInputCore.click(0,(down,delay)->events.add(down+":"+delay));
        FclInputCore.click(2,(down,delay)->events.add(down+":"+delay));
        FclInputCore.click(1,(down,delay)->events.add(down+":"+delay));
        FclInputCore.click(3,(down,delay)->events.add(down+":"+delay));
        if (!events.equals(Arrays.asList("true:33","false:33","false:33")))
            throw new AssertionError(events);
        System.out.println("FCL input extraction: direction, key output and click tests passed");
    }
}
