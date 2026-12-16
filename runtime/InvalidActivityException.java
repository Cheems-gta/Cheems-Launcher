package javax.activity;

/**
 * LiteLoader.getMod(String) declares this exception from the Java 8 CORBA
 * module. Java 11 removed the module. Supply just the binary API used by
 * LiteLoader, in the legacy game classpath only.
 */
public class InvalidActivityException extends java.rmi.RemoteException {
    private static final long serialVersionUID = 1L;
    public InvalidActivityException() { super(); }
    public InvalidActivityException(String message) { super(message); }
    public InvalidActivityException(String message, Throwable cause) { super(message, cause); }
    public InvalidActivityException(Throwable cause) { super(null, cause); }
}
