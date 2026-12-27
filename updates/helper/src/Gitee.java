package win.cheems.updater;

import java.io.*;
import java.net.*;
import java.security.*;
import java.util.*;
import javax.net.ssl.HttpsURLConnection;

/** One signed release only. No remote configuration or arbitrary download URLs. */
final class Gitee {
    static final long TOTAL=350346618L, PART=80L*1024*1024;
    static final String APK="Cheems-Launcher-cheems.39.24.apk";
    static final String REPO="/Cheemsvery/cheems-updates";
    static final String SHA="ca3179c74dd6989faf69b2b245599d61a87df8a9bda252d8dff30238d2c3d0ba";
    static final String[] HASH={
        "decfebaa3fb1dc8e43b9023f392a26f224179580a9bf231a6aed669391317fad",
        "a884c872dc7f0b462e913388753fe9c64114f2e902de77136e1e5eca76279e90",
        "634532ba5dbf6ffa5d8a3e1907b36cf91ffb560400768a80168a53097b1ca61e",
        "6d867613f94a39b8baa80276478ed0e48a44e9ecdbe943a9f90bde4c30fa858f",
        "61759296a713c06502ca05c58202e16f4cbcb62c5f27d7b856bf6f6690fa84f6"
    };
    static String hex(byte[] digest){
        StringBuilder b=new StringBuilder();
        for(byte x:digest)b.append(Integer.toHexString((x&255)|256).substring(1));
        return b.toString();
    }
    static boolean allowed(URI u,String name){
        if(!"https".equals(u.getScheme())||u.getUserInfo()!=null||u.getFragment()!=null||
                (u.getPort()!=-1&&u.getPort()!=443)||u.getRawPath()==null)return false;
        String path=u.getRawPath();
        if("gitee.com".equals(u.getHost()))
            return path.matches(REPO+"/attach_files/[0-9]+/download/"+java.util.regex.Pattern.quote(name));
        return "foruda.gitee.com".equals(u.getHost())&&path.toLowerCase(Locale.ROOT)
                .matches("/attach_file/[0-9]+/"+java.util.regex.Pattern.quote(name.toLowerCase(Locale.ROOT)));
    }
    static HttpsURLConnection open(int index,long offset,long size)throws IOException{
        String name=APK+".00"+(index+1);
        URI address=URI.create("https://gitee.com"+REPO+"/releases/download/cheems.39.24/"+name);
        for(int hop=0;hop<4;hop++){
            HttpsURLConnection c=(HttpsURLConnection)address.toURL().openConnection();
            boolean keep=false;
            try{
                c.setConnectTimeout(16000);c.setReadTimeout(30000);c.setInstanceFollowRedirects(false);
                c.setRequestProperty("Accept-Encoding","identity");
                if(offset>0)c.setRequestProperty("Range","bytes="+offset+"-"+(size-1));
                int code=c.getResponseCode();
                if(code==301||code==302||code==303||code==307||code==308){
                    String location=c.getHeaderField("Location");
                    if(location==null||!allowed(address=address.resolve(location),name))
                        throw new SecurityException("Gitee 跳转验证失败");
                    continue;
                }
                if(code!=200&&code!=206)throw new IOException("Gitee HTTP "+code);
                if(code==206&&!("bytes "+offset+"-"+(size-1)+"/"+size).equals(c.getHeaderField("Content-Range")))
                    throw new IOException("分卷范围异常");
                long len=c.getContentLengthLong();
                if((len>=0&&len!=(code==206?size-offset:size))||
                   (c.getContentType()!=null&&c.getContentType().startsWith("text/html")))
                    throw new IOException("分卷长度或格式异常");
                keep=true;
                return c;
            } finally {if(!keep)c.disconnect();}
        }
        throw new IOException("Gitee 跳转过多");
    }
    static volatile long done;
    static volatile String phase="正在准备";
    static volatile boolean paused;
    static void check() throws InterruptedException {if(paused)throw new InterruptedException();}
    static String digest(File src,long start,long size)throws Exception{
        MessageDigest m=MessageDigest.getInstance("SHA-256");
        try(RandomAccessFile f=new RandomAccessFile(src,"r")){
            byte[] b=new byte[131072];
            f.seek(start);
            while(size>0){
                check();
                int n=f.read(b,0,(int)Math.min(b.length,size));
                if(n<0)throw new EOFException();
                m.update(b,0,n);size-=n;
            }
        }
        return hex(m.digest());
    }
    static void append(RandomAccessFile f,int index,long start,long size)throws Exception{
        long offset=f.length()-start;
        String label="Gitee  ·  分卷 "+(index+1)+" / 5";
        phase=label;
        HttpsURLConnection c=open(index,offset,size);
        try(InputStream in=new BufferedInputStream(c.getInputStream(),131072)){
            byte[] b=new byte[131072];
            // Gitee sometimes returns the complete part for a range request.
            long skip=c.getResponseCode()==200?offset:0;
            while(skip>0){
                check();
                phase="恢复进度  ·  跳过 "+(skip/1048576)+" MiB 已存内容";
                int n=in.read(b,0,(int)Math.min(skip,b.length));
                if(n<0)throw new EOFException();
                skip-=n;
            }
            phase=label;
            f.seek(start+offset);
            while(offset<size){
                check();
                int n=in.read(b,0,(int)Math.min(size-offset,b.length));
                if(n<0)throw new EOFException();
                f.write(b,0,n);offset+=n;done=start+offset;
            }
            if(in.read()!=-1)throw new IOException("分卷超长");
        } finally {c.disconnect();}
    }
    static void download(File src)throws Exception{
        try(RandomAccessFile f=new RandomAccessFile(src,"rw")){
            if(f.length()>TOTAL)f.setLength(0);
            done=f.length();
            if(src.getUsableSpace()<TOTAL-done+8388608L)throw new IOException("请先清理手机存储空间");
            for(int i=0;i<HASH.length;i++){
                long start=PART*i,size=Math.min(PART,TOTAL-start);
                for(int retry=0;;retry++){
                    check();
                    try{
                        if(f.length()<start+size)append(f,i,start,size);
                        phase="校验分卷 "+(i+1)+" / 5";
                        if(HASH[i].equals(digest(src,start,size)))break;
                        f.setLength(start);done=start;
                        throw new IOException("分卷校验未通过");
                    }catch(IOException problem){
                        check();
                        if(retry>=3)throw problem;
                        phase="等待 Gitee 重连  ·  "+(retry+1)+"/3";
                        Thread.sleep(1500L<<retry);
                    }
                }
            }
        }
        phase="校验完整安装包和签名";
        if(src.length()!=TOTAL||!SHA.equals(digest(src,0,TOTAL)))throw new SecurityException("安装包校验未通过");
    }
}
