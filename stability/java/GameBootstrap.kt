package com.tungsten.fcl.activity

import android.app.AlertDialog
import android.content.Intent
import android.os.Bundle
import android.widget.ImageView
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.lifecycle.lifecycleScope
import com.mio.JavaManager
import com.mio.manager.RendererManager
import com.mio.plugin.DriverPlugin
import com.mio.util.DisplayUtil
import com.tungsten.fcl.R
import com.tungsten.fcl.game.LauncherHelper
import com.tungsten.fcl.setting.ConfigHolder
import com.tungsten.fcl.setting.Controllers
import com.tungsten.fcl.setting.Profiles
import com.tungsten.fclcore.auth.AuthInfo
import com.tungsten.fclcore.auth.microsoft.MicrosoftSession
import com.tungsten.fclcore.game.Arguments
import com.tungsten.fclcore.game.LaunchOptions
import com.tungsten.fclcore.util.Logging
import com.tungsten.fclcore.util.versioning.GameVersionNumber
import com.tungsten.fclauncher.utils.FCLPath
import com.tungsten.fcllibrary.component.theme.ThemeEngine
import io.flutter.plugin.common.MethodCall
import java.nio.file.Paths
import java.util.UUID
import kotlin.coroutines.resume
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext

// FCL's static bridge and its window must live in the same VM. Jar tools still use JVMActivity.
class CheemsGameWindow : JVMActivity()

class GameBootstrap : ComponentActivity() {
    var lowResolution = false
        private set

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        setContentView(R.layout.cheems_loading_cover)
        findViewById<ImageView>(R.id.cheems_loading_image).setImageResource(R.drawable.cheems_scenery)
        val progress = findViewById<TextView>(R.id.cheems_loading_version)
        progress.text = "正在准备游戏"
        lifecycleScope.launch {
            try {
                val call = GameSession.take(requireNotNull(intent.extras?.getBinder("session")))
                val version = requireNotNull(call.argument<String>("version"))
                lowResolution = call.argument<Boolean>("compatibilityGraphics") == true
                ThemeEngine.getInstance().setupThemeEngine(this@GameBootstrap)
                withContext(Dispatchers.IO) {
                    FCLPath.loadPaths(this@GameBootstrap)
                    Logging.start(Paths.get(FCLPath.LOG_DIR, "game-process"))
                    ConfigHolder.init()
                    RendererManager.init(this@GameBootstrap)
                    Controllers.init()
                    Controllers.ensureCheemsController()
                    android.system.Os.setenv("CHEEMS_ANDROID_ABORT", "1", true)
                    JavaManager.init()
                }
                val profile = Profiles.getSelectedProfile()
                val repo = profile.repository
                val gameVersion = withContext(Dispatchers.IO) {
                    check(repo.hasVersion(version))
                    repo.getGameVersion(repo.getResolvedVersion(version)).orElse(version)
                }
                val auth = authentication(call, gameVersion)
                val setting = profile.getVersionSetting(version)
                DriverPlugin.selected = DriverPlugin.driverList.find { it.driver == setting.driver }
                    ?: DriverPlugin.driverList.first()
                DisplayUtil.updateWindowSize(this@GameBootstrap)
                val display = DisplayUtil.currentDisplayMetrics
                DisplayUtil.screenWidth = window.decorView.width.takeIf { it > 0 } ?: display.widthPixels
                DisplayUtil.screenHeight = window.decorView.height.takeIf { it > 0 } ?: display.heightPixels
                LauncherHelper(this@GameBootstrap, profile, null, version)
                    .launchFromCheems(auth, call.argument<String>("scenery") ?: "meadow", { stage ->
                        progress.text = when (stage) {
                            "launch.state.version" -> "读取版本配置"
                            "launch.state.mods" -> "检查模组"
                            "launch.state.java" -> "选择 Java"
                            "launch.state.dependencies" -> "补全游戏文件"
                            "launch.state.logging_in" -> "准备账号"
                            else -> "正在启动 Minecraft"
                        }
                    }, ::choose)
                finish() // The game window has inherited the result target.
            } catch (cancelled: CancellationException) {
                setResult(RESULT_OK)
                finish()
            } catch (failure: Exception) {
                setResult(RESULT_FIRST_USER, Intent().putExtra("failure", failure.javaClass.simpleName))
                finish()
            }
        }
    }

    private suspend fun choose(message: String, buttons: List<String>): Int =
        suspendCancellableCoroutine { continuation ->
            val dialog = AlertDialog.Builder(this).setMessage(message)
                .setOnCancelListener { if (continuation.isActive) continuation.cancel() }
            val ids = intArrayOf(AlertDialog.BUTTON_POSITIVE, AlertDialog.BUTTON_NEGATIVE, AlertDialog.BUTTON_NEUTRAL)
            val window = dialog.create()
            buttons.forEachIndexed { index, label ->
                window.setButton(ids[index], label) { _, _ ->
                    if (continuation.isActive) continuation.resume(index)
                }
            }
            continuation.invokeOnCancellation { runOnUiThread { window.dismiss() } }
            window.show()
        }
    private fun authentication(call: MethodCall, gameVersion: String): AuthInfo {
        val name = requireNotNull(call.argument<String>("name"))
        require(name.matches(Regex("[A-Za-z0-9_]{1,16}")))
        val id = requireNotNull(call.argument<String>("profileId")).replace("-", "")
        require(id.matches(Regex("[A-Fa-f0-9]{32}")))
        val uuid = UUID.fromString(id.replace(Regex("(.{8})(.{4})(.{4})(.{4})(.{12})"), "$1-$2-$3-$4-$5"))
        val token = call.argument<String>("token")
        if (token != null) {
            val expires = requireNotNull(call.argument<Number>("expires")).toLong()
            require(token.isNotBlank() && expires > System.currentTimeMillis())
            // Cheems verifies ownership before handing the session to the HMCL core.
            return MicrosoftSession("Bearer", token, expires, null, null,
                MicrosoftSession.GameProfile(uuid, name)).toAuthInfo()
        }
        val demo = requireNotNull(call.argument<Boolean>("demo"))
        val restrictOnline = GameVersionNumber.compare(gameVersion, "1.17") >= 0
        return object : AuthInfo(name, uuid, "0", AuthInfo.USER_TYPE_LEGACY, "{}") {
            override fun getLaunchArguments(options: LaunchOptions): Arguments {
                var arguments = Arguments()
                if (demo) arguments = arguments.addGameArguments("--demo")
                if (restrictOnline) arguments = arguments.addGameArguments("--disableMultiplayer", "--disableChat")
                return arguments
            }
        }
    }
}
