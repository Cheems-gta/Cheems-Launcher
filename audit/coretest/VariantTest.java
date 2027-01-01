package win.cheems.independent;
import java.io.*;
import java.nio.file.*;
class VariantTest {
 public static void main(String[] args) throws Exception {
   Path temp=Files.createTempDirectory("cheems-variant-");
   File d=temp.resolve("1.21.1-fabric").toFile();
   Path pack=Files.createDirectories(d.toPath().resolve("shaderpacks"));
   Path source=pack.resolve(MiniatureCompat.SOURCE), dest=pack.resolve(MiniatureCompat.OUTPUT);
   try {
   var bytes=Files.readAllBytes(Path.of(args[0],"shaderpacks",MiniatureCompat.SOURCE));
   Files.write(source,new byte[43913]);
   MiniatureCompat.prepare(d);assert !Files.exists(dest);
   Files.write(source,bytes);MiniatureCompat.prepare(d);assert Files.exists(dest);
   assert java.util.Arrays.equals(bytes,Files.readAllBytes(source));
   byte[] next=Files.readAllBytes(dest);MiniatureCompat.prepare(d);
   assert java.util.Arrays.equals(next,Files.readAllBytes(dest));
   System.out.println("Modified input rejected; original preserved; re-run did not overwrite variant.");
   } finally {
     Files.deleteIfExists(dest);
     Files.deleteIfExists(source);
     Files.delete(pack);
     Files.delete(d.toPath());
     Files.delete(temp);
   }
 }
}
