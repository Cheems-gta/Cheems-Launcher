package win.cheems.probe;

import android.app.Activity;
import android.content.*;
import android.net.Uri;
import android.os.Bundle;
import android.provider.DocumentsContract;
import android.widget.TextView;
import java.io.*;

/** Separate test APK with no storage permissions. Use only the user-selected tree. */
public class TreeProbe extends Activity {
    public void onCreate(Bundle state) {
        super.onCreate(state);
        if (state==null) startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE),1);
    }
    protected void onActivityResult(int request,int result,Intent data) {
        super.onActivityResult(request,result,data);
        TextView message=new TextView(this);
        setContentView(message);
        try {
            if(result!=RESULT_OK) throw new IOException("no grant");
            Uri tree=data.getData();
            ContentResolver resolver=getContentResolver();
            String id=DocumentsContract.getTreeDocumentId(tree);
            if(!"mods/1.21.1-fabric".equals(id)) throw new IOException(id);
            Uri parent=DocumentsContract.buildDocumentUriUsingTree(tree,id);
            Uri jar=DocumentsContract.createDocument(resolver,parent,"application/java-archive","probe.jar");
            try(OutputStream out=resolver.openOutputStream(jar,"wt")) { out.write(88); }
            Uri next=DocumentsContract.renameDocument(resolver,jar,"probe.jar.disabled");
            try(InputStream in=resolver.openInputStream(next)) { if(in.read()!=88) throw new IOException("bad bytes"); }
            if(!DocumentsContract.deleteDocument(resolver,next)) throw new IOException("delete");
            message.setText("SAF passed");
        } catch(Exception e) {message.setText("SAF error "+e);e.printStackTrace();}
    }
}
