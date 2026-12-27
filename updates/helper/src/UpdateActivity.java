package win.cheems.updater;

import android.app.*;
import android.content.*;
import android.content.pm.*;
import android.graphics.*;
import android.graphics.drawable.*;
import android.net.Uri;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.widget.*;
import java.io.*;
import java.security.MessageDigest;
import java.util.Locale;

public final class UpdateActivity extends Activity {
    static final String TARGET="win.cheems.launcher.autonomous.stable";
    static final String CERT="ec5187d5ac13b70b96bcf6d9e0d25bbe07ef412179931681e3b442d78862d5ab";
    static volatile boolean busy,ready,complete;
    static volatile String error;
    static boolean started;
    TextView status,amount;
    ProgressBar progress;
    Button action;
    final Handler ui=new Handler(Looper.getMainLooper());
    boolean opened,permission;
    static File verified(Context c){return new File(c.getFilesDir(),"verified.apk");}
    static File partial(Context c){return new File(c.getFilesDir(),"candidate.apk");}
    static boolean signed(PackageInfo p)throws Exception{
        return p!=null&&TARGET.equals(p.packageName)&&p.signatures!=null&&p.signatures.length==1
          && CERT.equals(Gitee.hex(MessageDigest.getInstance("SHA-256").digest(p.signatures[0].toByteArray())));
    }
    static boolean current(Context c)throws Exception{
        PackageInfo p=c.getPackageManager().getPackageInfo(TARGET,PackageManager.GET_SIGNATURES);
        if(!signed(p))throw new SecurityException("现有 Cheems 签名不匹配，已停止更新");
        return p.versionCode>=1428;
    }
    void start(){
        if(busy)return;
        started=true;busy=true;ready=false;error=null;opened=false;Gitee.paused=false;
        Context c=getApplicationContext();
        new Thread(()->{
            try{
                if(current(c)){complete=true;return;}
                File temp=partial(c),apk=verified(c);
                if(apk.isFile()&&!apk.renameTo(temp))throw new IOException("无法读取已下载文件");
                Gitee.download(temp);
                PackageInfo p=c.getPackageManager().getPackageArchiveInfo(temp.getAbsolutePath(),PackageManager.GET_SIGNATURES);
                if(!signed(p)||p.versionCode!=1428||!"1.3.9.24-cheems.39.24".equals(p.versionName))
                    throw new SecurityException("包名、版本或签名不匹配，已停止安装");
                if(!temp.renameTo(apk))throw new IOException("无法保存安装包");
                ready=true;
            }catch(InterruptedException pause){error="已暂停，进度已保存";}
            catch(PackageManager.NameNotFoundException e){error="未找到 Cheems，请在已装启动器的用户空间运行";}
            catch(SecurityException e){error=e.getMessage()==null?"安全校验失败":e.getMessage();}
            catch(Exception e){
                String msg=e.getMessage();
                error=msg!=null&&msg.matches("(Gitee HTTP [0-9]+|[\\u4e00-\\u9fff，]+)")?msg:"Gitee 下载中断，已保存进度";
            }finally{busy=false;}
        },"GiteeUpdate").start();
    }
    void install(){
        opened=true;
        try{
            if(current(this)){finishUpdate();return;}
            if(!getPackageManager().canRequestPackageInstalls()){
                permission=true;
                startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,Uri.parse("package:"+getPackageName())));
                return;
            }
            permission=false;
            Intent i=new Intent(Intent.ACTION_INSTALL_PACKAGE,ApkProvider.URI);
            i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            startActivity(i);
        }catch(Exception e){status.setText("请在系统设置中允许更新助手安装应用，再点继续安装");}
    }
    void finishUpdate(){
        complete=true;ready=false;
        verified(this).delete();partial(this).delete();
    }
    int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    TextView line(LinearLayout parent,String text,int sp,int color){
        TextView view=new TextView(this);
        view.setText(text);view.setGravity(Gravity.CENTER);view.setTextSize(sp);view.setTextColor(color);
        view.setPadding(0,dp(5),0,dp(5));parent.addView(view);return view;
    }
    @Override public void onCreate(Bundle b){
        super.onCreate(b);
        if(b!=null){opened=b.getBoolean("opened");permission=b.getBoolean("permission");}
        int dark=0xff173e33,green=0xff216d54;
        ScrollView scroll=new ScrollView(this);scroll.setFillViewport(true);
        scroll.setBackground(new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,new int[]{0xffe1f3ec,0xfff7f9ed}));
        LinearLayout col=new LinearLayout(this);col.setOrientation(LinearLayout.VERTICAL);
        col.setGravity(Gravity.CENTER);col.setPadding(dp(26),dp(54),dp(26),dp(48));scroll.addView(col);
        ImageView icon=new ImageView(this);icon.setImageDrawable(getApplicationInfo().loadIcon(getPackageManager()));
        col.addView(icon,dp(52),dp(52));
        line(col,"Cheems 更新助手",23,dark).setTypeface(Typeface.DEFAULT_BOLD);
        line(col,"Cheems Launcher  ·  39.24",16,green);
        status=line(col,"准备下载",16,dark);
        progress=new ProgressBar(this,null,android.R.attr.progressBarStyleHorizontal);
        progress.setMax(1000);progress.setProgressTintList(android.content.res.ColorStateList.valueOf(green));
        col.addView(progress,dp(248),dp(16));
        amount=line(col,"",14,green);
        action=new Button(this);action.setTextColor(Color.WHITE);
        action.setBackgroundTintList(android.content.res.ColorStateList.valueOf(green));
        col.addView(action,dp(210),dp(56));
        line(col,"仅从 Gitee 下载  ·  请保持此页面打开\n覆盖安装，保留游戏、存档和设置",14,0xff466255);
        setContentView(scroll);
        action.setOnClickListener(v->{
            if(complete){finish();return;}
            if(busy){Gitee.paused=true;return;}
            if(ready){install();return;}
            start();ui.removeCallbacks(tick);ui.post(tick);
        });
        if(!started)start();
    }
    @Override protected void onSaveInstanceState(Bundle b){
        super.onSaveInstanceState(b);b.putBoolean("opened",opened);b.putBoolean("permission",permission);
    }
    final Runnable tick=new Runnable(){public void run(){
        boolean active=busy;
        long bytes=Gitee.done;
        boolean done=complete;
        if(done){finishUpdate();}
        progress.setProgress(done?1000:(int)(1000*bytes/Gitee.TOTAL));
        amount.setText(done?"可以关闭并卸载更新助手":String.format(Locale.ROOT,"%.2f / 334.12 MiB    %d%%",bytes/1048576d,100*bytes/Gitee.TOTAL));
        status.setText(done?"已安装 39.24 或更高版本":active?(Gitee.paused?"正在暂停…":Gitee.phase):
                ready?"安装包和签名已验证":error);
        action.setEnabled(!active||!Gitee.paused);
        action.setText(done?"完成":active?"暂停下载":ready?"继续安装":"继续下载");
        if(!active&&ready&&!opened){install();}
        if(active){getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);ui.postDelayed(this,350);}
        else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    }};
    @Override protected void onResume(){
        super.onResume();
        if(!busy&&ready){
            try{if(current(this))finishUpdate();}catch(Exception ignored){}
            if(permission&&getPackageManager().canRequestPackageInstalls())opened=false;
        }
        ui.removeCallbacks(tick);ui.post(tick);
    }
    @Override protected void onPause(){ui.removeCallbacks(tick);super.onPause();}
}
