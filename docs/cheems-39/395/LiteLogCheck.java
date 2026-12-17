package win.cheems.bootstrap;
import java.nio.file.*;
import java.net.URL;
import java.util.jar.*;
public class LiteLogCheck {
  public static void main(String[] args) throws Exception {
    for(String filename:args) {
      Path source=Path.of(filename);
      URL[] original={source.toUri().toURL()};
      URL[] result=LiteLogging.prepare(original);
      if(filename.contains("-1.12")) {assert original==result;continue;}
      assert result.length==2;
      try (var jar=new JarFile(Path.of(result[0].toURI()).toFile())) {
        assert jar.size()==2;
        for (var e:jar.stream().toList()) {
          String raw=new String(jar.getInputStream(e).readAllBytes(),"ISO-8859-1");
          assert !raw.contains("getMillis") && !raw.contains("core/helpers/Booleans") && !raw.contains("createLayout"):e;
        }
      }
      System.out.println(source.getFileName()+" adapted");
    }
  }
}
