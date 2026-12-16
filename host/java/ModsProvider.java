package win.cheems.independent;

import android.database.Cursor;
import android.database.MatrixCursor;
import android.os.CancellationSignal;
import android.os.ParcelFileDescriptor;
import android.provider.DocumentsProvider;
import android.provider.DocumentsContract.Document;
import android.provider.DocumentsContract.Root;
import java.io.*;
import java.nio.file.Files;

/** A SAF tree of instance mods only. The launcher, JVM, saves, prefs and
 * credentials are never represented by document IDs. */
public final class ModsProvider extends DocumentsProvider {
    private static final String TOP="mods";
    private static final String[] COLUMNS={Document.COLUMN_DOCUMENT_ID,Document.COLUMN_DISPLAY_NAME,
            Document.COLUMN_MIME_TYPE,Document.COLUMN_FLAGS,Document.COLUMN_SIZE,Document.COLUMN_LAST_MODIFIED};
    @Override public boolean onCreate() { return true; }
    @Override public Cursor queryRoots(String[] projection) {
        MatrixCursor rows=new MatrixCursor(projection!=null?projection:new String[] {
            Root.COLUMN_ROOT_ID,Root.COLUMN_DOCUMENT_ID,Root.COLUMN_TITLE,Root.COLUMN_SUMMARY,
            Root.COLUMN_FLAGS,Root.COLUMN_ICON});
        rows.newRow().add(Root.COLUMN_ROOT_ID,TOP).add(Root.COLUMN_DOCUMENT_ID,TOP)
            .add(Root.COLUMN_TITLE,"Cheems Launcher").add(Root.COLUMN_SUMMARY,"Mods")
            .add(Root.COLUMN_FLAGS,Root.FLAG_LOCAL_ONLY|Root.FLAG_SUPPORTS_IS_CHILD)
            .add(Root.COLUMN_ICON,getContext().getApplicationInfo().icon);
        return rows;
    }
    private File base() throws IOException {
        File base=new File(getContext().getFilesDir().getCanonicalFile(),"instances");
        if(!base.equals(base.getCanonicalFile())) throw new IOException();
        return base;
    }
    private static FileNotFoundException invalid() { return new FileNotFoundException("无效的 Mod 目录或文件"); }
    private static boolean validName(String name) {
        return name!=null && !name.startsWith(".") && name.length()<=184 &&
                name.matches("[^/\\\\\\p{Cntrl}]+[.](jar|litemod)([.]disabled)?");
    }
    private File resolve(String id, boolean create) throws FileNotFoundException {
        if(id==null) throw invalid();
        try {
            File base=base();
            if (TOP.equals(id) && !create) return base;
            String[] parts=id.split("/",-1);
            if (parts.length<2 || parts.length>3 || !TOP.equals(parts[0])) throw invalid();
            String key=parts[1];
            int sep=key.lastIndexOf('-');
            if(sep<=0 || !key.matches("[a-zA-Z0-9._+-]+") ||
                    ModLibrary.entry(key.substring(0,sep),key.substring(sep+1))<=0) throw invalid();
            File mods=new File(base,key+"/mods");
            if (!mods.isDirectory() || !mods.equals(mods.getCanonicalFile())) throw invalid();
            if (parts.length==2 && !create) return mods;
            if (parts.length!=3 || !validName(parts[2])) throw invalid();
            File jar=new File(mods,parts[2]);
            if (!jar.equals(jar.getCanonicalFile()) || Files.isSymbolicLink(jar.toPath()) ||
                    (create?jar.exists():!jar.isFile())) throw invalid();
            return jar;
        } catch(IOException | RuntimeException e) { throw invalid(); }
    }
    private void row(MatrixCursor rows,String id) throws FileNotFoundException {
        File file=resolve(id,false);
        boolean dir=TOP.equals(id)||file.isDirectory();
        int flags=TOP.equals(id)?0:dir?Document.FLAG_DIR_SUPPORTS_CREATE:
            Document.FLAG_SUPPORTS_WRITE|Document.FLAG_SUPPORTS_DELETE|Document.FLAG_SUPPORTS_RENAME;
        rows.newRow().add(Document.COLUMN_DOCUMENT_ID,id)
            .add(Document.COLUMN_DISPLAY_NAME,TOP.equals(id)?"Mods":id.substring(id.lastIndexOf('/')+1))
            .add(Document.COLUMN_MIME_TYPE,dir?Document.MIME_TYPE_DIR:"application/java-archive")
            .add(Document.COLUMN_FLAGS,flags).add(Document.COLUMN_SIZE,dir?null:file.length())
            .add(Document.COLUMN_LAST_MODIFIED,file.lastModified());
    }
    @Override public Cursor queryDocument(String id,String[] projection) throws FileNotFoundException {
        MatrixCursor rows=new MatrixCursor(projection==null?COLUMNS:projection);
        row(rows,id);
        return rows;
    }
    @Override public Cursor queryChildDocuments(String parent,String[] projection,String order) throws FileNotFoundException {
        MatrixCursor rows=new MatrixCursor(projection==null?COLUMNS:projection);
        File dir=resolve(parent,false);
        String[] names=dir.list();
        if(names!=null) for(String name:names) {
            try { row(rows,parent+"/"+name); } catch(FileNotFoundException hidden) { /* not a Mod */ }
        }
        return rows;
    }
    @Override public boolean isChildDocument(String parent,String id) {
        try {
            return id.startsWith(parent+"/") && resolve(parent,false).isDirectory() && resolve(id,false)!=null;
        } catch(FileNotFoundException e) { return false; }
    }
    @Override public ParcelFileDescriptor openDocument(String id,String mode,CancellationSignal cancel) throws FileNotFoundException {
        File file=resolve(id,false);
        if (!file.isFile()) throw invalid();
        return ParcelFileDescriptor.open(file,ParcelFileDescriptor.parseMode(mode));
    }
    @Override public String createDocument(String parent,String mime,String name) throws FileNotFoundException {
        if (TOP.equals(parent) || !validName(name)) throw invalid();
        String id=parent+"/"+name;
        try {
            if (resolve(id,true).createNewFile()) return id;
        } catch(IOException e) { throw invalid(); }
        throw invalid();
    }
    @Override public String renameDocument(String id,String name) throws FileNotFoundException {
        File from=resolve(id,false);
        if(!from.isFile() || !validName(name)) throw invalid();
        String dest=id.substring(0,id.lastIndexOf('/')+1)+name;
        try { Files.move(from.toPath(),resolve(dest,true).toPath()); return dest; }
        catch(IOException e) { throw invalid(); }
    }
    @Override public void deleteDocument(String id) throws FileNotFoundException {
        File file=resolve(id,false);
        if(!file.isFile() || !file.delete()) throw invalid();
    }
}
