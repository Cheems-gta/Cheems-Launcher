package win.cheems.independent;

import java.io.*;
import java.nio.charset.StandardCharsets;

/** Minecraft draws a centered row of nine 20-unit slots in scaled GUI coordinates. */
final class Hotbar {
    private int requested;
    private boolean unicode;
    private final int[] keys = {49,50,51,52,53,54,55,56,57};

    static Hotbar read(File options) {
        Hotbar bar = new Hotbar();
        if (!options.isFile() || options.length() > 1048576) return bar;
        try (var in = new BufferedReader(new InputStreamReader(new FileInputStream(options), StandardCharsets.UTF_8))) {
            String line;
            while ((line=in.readLine())!=null) {
                if (line.startsWith("guiScale:")) {
                    try { bar.requested = Math.max(0,Integer.parseInt(line.substring(9))); }
                    catch (NumberFormatException ignored) { bar.requested = 0; }
                }
                if (line.equals("forceUnicodeFont:true")) bar.unicode = true;
                if (line.startsWith("key_key.hotbar.") && line.length()>16) {
                    int index = line.charAt(15)-'1';
                    if (index<0 || index>=9 || line.charAt(16)!=':') continue;
                    String value = line.substring(17);
                    if (value.matches("key[.]keyboard[.][a-z0-9]"))
                        bar.keys[index] = Character.toUpperCase(value.charAt(value.length()-1));
                }
            }
        } catch(IOException ignored) { return new Hotbar(); }
        return bar;
    }

    int key(int width,int height,int viewWidth,int viewHeight,float x,float y) {
        if(width<=0 || height<=0 || viewWidth<=0 || viewHeight<=0) return -1;
        int scale = Math.max(1, Math.min(width/320,height/240));
        if(requested>0) scale=Math.min(requested,scale);
        if(unicode && (scale&1)!=0) scale++;
        int w=(width+scale-1)/scale, h=(height+scale-1)/scale;
        double pos=(double)x*w/viewWidth - (w/2 - 90);
        double bottom=(double)(viewHeight-y)*h/viewHeight;
        if(pos<0 || pos>=180 || bottom<0 || bottom>22) return -1;
        return keys[(int)(pos/20)];
    }
}
