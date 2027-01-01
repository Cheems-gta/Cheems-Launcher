package win.cheems.independent;
import java.io.*;
import java.nio.file.*;
class VariantTest {
 public static void main(String[] args) throws Exception {
   File d=new File(args[0]);Path pack=d.toPath().resolve("shaderpacks");
   Path source=pack.resolve(MiniatureCompat.SOURCE), dest=pack.resolve(MiniatureCompat.OUTPUT);
   var bytes=Files.readAllBytes(source);
   Files.write(source,new byte[43913]);
   MiniatureCompat.prepare(d);assert !Files.exists(dest);
   Files.write(source,bytes);MiniatureCompat.prepare(d);assert Files.exists(dest);
   assert java.util.Arrays.equals(bytes,Files.readAllBytes(source));
   byte[] next=Files.readAllBytes(dest);MiniatureCompat.prepare(d);
   assert java.util.Arrays.equals(next,Files.readAllBytes(dest));
   System.out.println("Modified input rejected; original preserved; re-run did not overwrite variant.");
 }
}
