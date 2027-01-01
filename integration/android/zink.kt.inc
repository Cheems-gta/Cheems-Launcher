                var software = gameVersion == "1.21.1" && call.argument<Boolean>("cheemsCpu") == true
                var zink = gameVersion == "1.21.1" && call.argument<Boolean>("cheemsZink") == true
                if (zink) {
                    val graphics = profile.getVersionSetting(version)
                    val custom = !graphics.isVKDriverSystem
                    val driver = if (custom) DriverPlugin.driverList.find { it.driver == graphics.driver }
                        ?: DriverPlugin.driverList.first() else null
                    progress.text = "正在检查 Vulkan 驱动"
                    val caps = com.mio.device.VulkanCheckManager.check(custom, driver)
                    val missing = when {
                        caps == null -> "无法读取 Vulkan 驱动能力"
                        caps.apiVersionMajor < 1 || (caps.apiVersionMajor == 1 && caps.apiVersionMinor < 1) ->
                            "驱动仅支持 Vulkan ${caps.versionString}，需要 1.1 或更新版本"
                        else -> listOf("logicOp", "shaderClipDistance", "geometryShader", "fillModeNonSolid")
                            .filter { caps.features[it] != true }
                            .takeIf { it.isNotEmpty() }?.joinToString("、", prefix = "驱动缺少 ")
                    }
                    if (missing != null) {
                        Logging.LOG.warning("Cheems Zink preflight: $missing")
                        val decision = choose("当前驱动无法确认支持 Mesa Zink。$missing。\n\n可仅本次使用 CPU 渲染，速度会较慢。不会更改光影包和默认设置。",
                            listOf("本次使用 Softpipe", "取消启动"))
                        if (decision != 0) throw CancellationException("Incompatible Vulkan device")
                        zink = false
                        software = true
                    }
                }
                repo.setCheemsMesa(version, zink, software)
                if (software || zink) lowResolution = true
