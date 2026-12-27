package win.cheems.updater;

import android.content.*;
import android.database.*;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.provider.OpenableColumns;
import java.io.*;
import java.util.*;

public final class ApkProvider extends ContentProvider {
    static final Uri URI=Uri.parse("content://win.cheems.updater.verified/Cheems-39.24.apk");
    static final String TYPE="application/vnd.android.package-archive";
    public boolean onCreate(){return true;}
    public String getType(Uri uri){return URI.equals(uri)?TYPE:null;}
    private File file(){return new File(getContext().getFilesDir(),"verified.apk");}
    public ParcelFileDescriptor openFile(Uri uri,String mode)throws FileNotFoundException{
        if(!URI.equals(uri)||!"r".equals(mode))throw new FileNotFoundException();
        return ParcelFileDescriptor.open(file(),ParcelFileDescriptor.MODE_READ_ONLY);
    }
    public Cursor query(Uri uri,String[] projection,String where,String[] args,String sort){
        if(!URI.equals(uri))return null;
        String name=OpenableColumns.DISPLAY_NAME,size=OpenableColumns.SIZE;
        List<String> columns=new ArrayList<>();
        for(String c:projection==null?new String[]{name,size}:projection)
            if(name.equals(c)||size.equals(c))columns.add(c);
        MatrixCursor cursor=new MatrixCursor(columns.toArray(new String[0]));
        MatrixCursor.RowBuilder row=cursor.newRow();
        for(String c:columns)row.add(name.equals(c)?uri.getLastPathSegment():file().length());
        return cursor;
    }
    public int delete(Uri u,String s,String[]a){throw new UnsupportedOperationException();}
    public int update(Uri u,ContentValues v,String s,String[]a){throw new UnsupportedOperationException();}
    public Uri insert(Uri u,ContentValues v){throw new UnsupportedOperationException();}
}
