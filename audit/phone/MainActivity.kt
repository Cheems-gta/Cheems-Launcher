package win.cheems.routecheck
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.pm.PackageManager
import java.io.File
import java.security.MessageDigest

// Run the Flutter update UI unchanged against the public feed. Simulate the
// previous version code and unmetered connection in this disposable app only.
class MainActivity: FlutterActivity() {
  override fun configureFlutterEngine(engine: FlutterEngine) {
    super.configureFlutterEngine(engine)
    val apk=File(cacheDir,"update.apk")
    MethodChannel(engine.dartExecutor.binaryMessenger,"win.cheems/game").setMethodCallHandler { call, reply ->
      when(call.method){
        "updateVersion" -> reply.success(1428)
        "updateFile" -> reply.success(apk.absolutePath)
        "unmeteredUpdate" -> reply.success(true)
        "gameRunning" -> reply.success(false)
        "verifyUpdate" -> {
          Thread {
            val data=packageManager.getPackageArchiveInfo(apk.absolutePath,PackageManager.GET_SIGNATURES)
            val sig=MessageDigest.getInstance("SHA-256").digest(data!!.signatures!![0].toByteArray()).joinToString(""){"%02x".format(it)}
            check(sig=="ec5187d5ac13b70b96bcf6d9e0d25bbe07ef412179931681e3b442d78862d5ab")
            check(data.versionCode==1429 && data.packageName=="win.cheems.launcher.autonomous.stable" && data.versionCode==call.argument<Int>("code"))
            runOnUiThread {
              android.util.Log.i("CheemsAuto","verified ${data.versionCode} ${apk.length()}")
              reply.success("verified")
            }
          }.start()
        }
        "installUpdate" -> error("Must wait for user installation request")
        else -> reply.notImplemented()
      }
    }
  }
}
