import java.lang.invoke.MethodHandles;
import java.lang.invoke.MethodType;

public final class FmlIntegerCheck {
    public static void main(String[] args) throws Throwable {
        var parse = MethodHandles.publicLookup().findStatic(
            Class.forName("org.apache.logging.log4j.core.helpers.Integers"),
            "parseInt", MethodType.methodType(int.class, String.class, int.class));
        for (String value : new String[]{null, "", "42x", "2147483648", " 3"}) {
            if ((int)parse.invokeExact(value, 17) != 17) throw new AssertionError();
        }
        for (int i : new int[]{-1, 0, 42, Integer.MAX_VALUE}) {
            if ((int)parse.invokeExact(String.valueOf(i), 17) != i) throw new AssertionError();
        }
        System.out.println("Legacy FML parseInt descriptor and fallback verified");
    }
}
