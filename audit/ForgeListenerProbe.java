import java.util.function.Consumer;
import net.jodah.typetools.TypeResolver;

/** Exercise the method reference resolution used by EventBus 0.9.3 on Java 21. */
public final class ForgeListenerProbe {
    static final class RegistrationEvent {}
    private void register(RegistrationEvent event) {}

    public static void main(String[] args) {
        Consumer<RegistrationEvent> listener = new ForgeListenerProbe()::register;
        Class<?> resolved = TypeResolver.resolveRawArgument(Consumer.class, listener.getClass());
        if (resolved != RegistrationEvent.class) throw new AssertionError(resolved);
        System.out.println("Forge listener type resolved: " + resolved);
    }
}
