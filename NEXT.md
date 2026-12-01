# 下一任务
1. 运行 Preview CI，检查真实构建结果，修复错误并产出 debug APK。
2. Android 手机测试官方目录、筛选、选择版本、网络错误重试。
3. 记录构建 SHA、日志和设备测试结果，通过后开始 Flutter/Rust 接口集成。

4. 测试虚拟按键编辑器：新增、中文/Unicode、拖动边界、大小、删除、保存重启恢复。
5. 游戏运行层就绪后，接入键盘按下/释放、多指与文本输入；验证 Android、iOS/iPadOS。

6. 验证 v0.1.2 CI 和手机端版本详情/JAR 下载；之后开发资源索引、库依赖、平台规则及实例安装；再进行正版认证和 Java 运行层。不要将已下载 JAR 标成完整安装。

7. 优先验证此次 CI 修复后的 Flutter 测试、APK 构建与 artifact，若失败读取实际日志后修复，不提前推进新功能。

8. 验证 v0.1.3 Android CI；实机确认横屏、版本 1.21 系列的完整资源下载、失败重试与重复校验。随后优先做 Android ARM64 Java 运行环境、LWJGL/图形桥接、正版登录及启动参数；旧版本特殊资源映射后续处理。

9. 验证 v0.1.4 CI 打包检查；仅使用匹配提交号的 APK，检查设置中的版本和实际方向，并测试资源/依赖下载。若仍失败获取具体错误日志，不继续叠加功能。

10. 验证 v0.1.5 横屏 640×360/800×360 下的按钮可见性及预检。核心阻塞：Android ARM64 JVM、LWJGL/GL 图形桥、正版登录与授权。优先实际运行层集成；不能将启动检查冒充启动成功。

11. runtime-preview：先确认原生宿主与 Flutter AAR 构建通过；复核第三方许可证和所有凭据日志，合法授权流程与游戏所有权校验；再进行真机 JVM 探针、图形和 Minecraft 启动测试。不得将宿主 Java 测试或编译成功误报成手机游戏可运行。

12. 验证补齐 JDK8/17/21 后的 runtime-experiment CI；读取真实失败日志继续排查，不发布未经审查的运行层 APK。

13. 验证新模拟器任务实际输出 CHEEMS_JVM_OK 与 Java8/x86_64；如失败按日志修复运行时解压、初始化和架构兼容。之后 ARM64 真机、Java17/21、图形/输入和授权审查，未通过前不发布可玩版本。

14. 验证软件模拟回退后的 Android 启动及探针；若环境仍不能启动模拟器，明确记录测试环境阻塞，不将其误报成 APK 或 JVM 失败。

15. 验证显式 Java8 固定 JVM-only 探针；读取阶段日志和真实 latestlog，如失败定位到具体原生初始化阶段。通过后另测 AWT/图形、ARM64 和正版启动。正式分支不变。

16. 在干净 Android 模拟器复验安装完成后的 Java 8 标记；通过后验证 ARM64 游戏所需的 Java 17/21、图形、输入和正版会话。

17. 验证 Java8 回归、Java21 真实执行和 APK 双 64-bit ABI 检查；之后 ARM64 真机、独立图形测试、输入桥、安全正版认证及真实游戏测试。首个可玩目标优先支持需要 Java21 的一个现代版本，不改变正式 UI。

18. 第二阶段：验证 Java8/17/21 各自字节码级别在 Android 模拟器执行及双 ABI 归档检查，完成 ARM64 设备验证后才能标记第二阶段完成。再推进独立图形验证。保持正式界面不变。

19. 第三阶段先验证固定 LWJGL 图形探针真实像素回读与交换缓冲。若失败，依阶段日志修复 Surface/GLFW/native 路径/renderer，不用 Android 原生 GLES 成功替代 Java OpenGL 验证；后续再测 shader/texture/GL3.2 功能与 ARM64。仍不发布 APK、不使用游戏或账号。

20. 复验图形日志初始化修复后的原生 Surface、GLFW、Java21 和红绿像素回读；如果失败按实际阶段日志修复。不将 JVM 回归通过误报成图形通过。

21. 复验高级图形管线探针：GLSL150 shader、纹理、VBO/VAO、FBO、深度测试及 blit 后实际像素。若失败按具体阶段修复。通过后进一步检查 ARM64 图形设备及正版启动集成，不以 SwiftShader 模拟器结果代替真机。

22. 第四阶段先验证账号模块 mock CI；再由授权开发者获得独立微软应用注册及 Minecraft API 审批，接入验证过的 HTTPS App Link、系统浏览器和 Android Keystore 安全会话，真实正版账号授权测试。尊重 Xbox/家庭限制，不借用 ID，不把模拟成功当真实登录。

23. 第五阶段先验证启动计划单元测试，再通过官方实际 1.21.1 元数据和下载内容核对参数/依赖，衔接安全的 Android Native 游戏启动桥。真实微软应用审批、会话、ARM64 验证、许可证审查继续保留为发布阻塞；未获正版授权不启动实际 Minecraft。

24. 检查 official-install 任务实际下载、逐文件校验与最终 classpath 结果；结合已有移动 LWJGL/JVM 准备 native 游戏入口。

25. 确认移动类路径在模拟器产生 Mobile LWJGL modules resolved 和图形回读标记。将同一组装函数接入已校验的 41 项游戏类路径，验证 Java21 能解析官方 Main 入口，再接授权会话和触屏。

26. 核对 Android JVM 的 Official 1.21.1 client main resolved 和图形标记。随后接入正式授权回调、会话与游戏活动；该类加载测试不调用 main，也不验证进世界。

27. 核实浏览器插件的 Flutter AAR、原生 APK 集成和回归测试。把已授权会话及已校验的实际游戏计划接入非导出的游戏活动，逐项检查 token 传递及日志。再验证 ARM64 世界和触屏。

28. 确认 1.21.1 图形测试经过匿名管道回归通过；随后从已验证会话构造参数，在非导出的游戏 Activity 中启动固定 minecraft 目标。继续保留账号、触控和 ARM64 世界验收。

29. 读取跨进程 Binder/管道 CI 实际结果，修复任何编译或运行失败。将移动、视角与方块操作接入独立游戏 Surface，验证输入事件，再测试真实授权和 ARM64 世界。

30. 检查新 Android touch key mouse cursor verified 标记；失败按实际 GLFW 队列/坐标/回调日志修复。随后验证同时按键与视角、多指释放、连接已有自定义布局、IME/热栏和游戏世界。真实登录及 ARM64、许可证仍为发布阻塞。

31. 在新版日志中核对注入、覆盖层 down/up、五项 GLFW 回调三处结果；根据首个缺失事件继续定位。通过后验证多指操作。

32. 复验分阶段触控确认，检查 W ACK 后菜单真实事件、覆盖层 action=-2、GLFW mouse/cursor 回调；若仍无事件查 Android 输入分发及焦点，若事件到达却无回调查 native 输入队列。通过后才做多指。

33. 验证无指针直接触控：菜单 tap/drag 实际到达 GLFW 坐标及左键顺序、隐藏模式标记；保留多指和抓取相对视角后续验收。Android TYPE_NULL 不能代替游戏自身可能绘制的光标检查，需真实游戏验证。

34. 验证 CI 全屏教程初始化与窗口焦点，确认 W 和直接触摸坐标/鼠标回调、隐藏模式全部通过。若焦点正确仍失败，定位实际 overlay/native 队列。之后再验证多指及真机。

35. 复验多指合成 View 分发和实际 GLFW 回调标记，定位失败的具体计数/重叠/光标阶段。通过后接自定义布局、热栏和 IME，仍需要真实授权游戏、ARM64 设备及稳定性验收。

36. 复验摇杆新增 Virtual joystick diagonal cardinal neutral verified 标记及所有旧回归；若失败定位触屏坐标、方向转换及计数。然后接自定义布局、热栏与 IME，保留真实授权/ARM64/稳定性验收。

37. 验证 CI HOME ANR 恢复后真实 ADB 摇杆上拖、直接点击和合成多指/方向/回中所有回调；若环境仍阻塞，区分未注入与实际输入失败。通过后自定义布局、热栏和 IME。

38. 复验新 Dart 布局测试及 Custom layout key callback verified；再接快捷物品栏和聊天输入，保留摇杆/直接触屏/多指回归，真实账号、ARM64、稳定性验收不跳过。

39. 复验修复后的 Dart 布局测试、APK 和 Custom layout key callback verified；如还有编译错误按真实日志修复，之后再开发热栏/IME。

40. 验证固定 Java8/17/21 每进程单次启动与全部图形/触控/布局回归；若仍失败按实际 JVM 日志定位，不跳过测试。之后热栏与 IME。

41. 核对 46220439044 的最终模拟器日志与后续热栏提交的 Hotbar scroll callbacks verified 断言，优先修复首个失败步骤。之后验证真实授权的 ARM64 单人世界、移动、破坏、放置与换格，并核对实际安装包摘要及提交。

42. 配置已获准的微软 public client ID 及回调域名后，在 runtime-preview 手动运行 device_candidate。按 build.txt 的实际证书指纹关联该包的 HTTPS 回调，使用同一 APK 在 ARM64 验证应用链接、登录、进入世界、移动、换格、破坏和放置，并核对 SHA256SUMS。

43. 核对 46223293800 第二次运行及后续提交的 AAR、APK 和模拟器结果；有明确的剩余错误则继续定位。真机候选仍需有效应用注册和验收设备。

44. 候选通过 CI 后，使用同一 APK 对应的 assetlinks.json，在配置的回调主机发布到 /.well-known/assetlinks.json，并验证 ARM64 手机上实际链接回跳。结合相同候选的归档摘要执行世界和触控验收。

45. 核对模拟器输出的 Installed APK SHA-256，真机验收对归档 APK 执行 bash runtime/verify_installed_apk.sh <APK> 并附输出，随后验证正版登录、世界和触控。

46. 真机若出现「游戏启动失败」，只取 CheemsGame 固定阶段日志进行初步定位；继续核对安装包摘要和游戏内操作证据。

47. 检查新 CI 的签名验证和模拟器安装摘要，授权条件满足后再用候选制品做 ARM64 游戏验收。

48. 检查签名修复后的 CI，确认模拟器实际安装的 APK 通过生成证书指纹校验。

49. CI 确认签名 API 返回的指纹与本次构建证书一致。ARM64 正版授权、单人世界及触控验收仍待实际运行。

50. 根据用户提供的审核通过邮件，解除等待审核这一外部前置；确认获准 AppID 与注册的 HTTPS /oauth/callback，配置 CHEEMS_MICROSOFT_CLIENT_ID、CHEEMS_AUTH_HOST 后手动运行 device_candidate。候选 CI 通过后，将该 APK 的 assetlinks.json 发布到实际回调主机，验证同一 APK 的正版授权、ARM64 世界、输入与稳定性。未配置变量不构建授权候选，不使用其他应用 ID 或绕过所有权。

51. 检查显式 [device-candidate] 提交触发的 runtime-preview CI，确认两项变量已设置、签名与模拟器回归成功及 arm64-device-test 归档。使用同次归档的 assetlinks.json 更新 Pages 站点，再验证 Android App Links 和正版账户/实际单人世界。若实际正确客户端 ID 未获白名单，按 Mojang 官方申请流程修正，不绕过授权。

52. 验证账号选择参数的测试与新版候选归档；使用该次 APK 签名更新回调站点，安全备份旧数据后安装新版。让用户自行在微软官方页面选择已购买 Java 版的账号，再验证权益/玩家资料及 1.21.1 实际世界；如果仍失败需区分真实权益响应与当前保守匹配，不放宽验证或收集账号凭据。

53. 验证 prompt=login 候选 CI，发布同次签名关联后再测试。用户若仍失败，需要当前 APK 构建号、是否显示官方登录页面、返回启动器后的固定错误提示（不收集账号密码、验证码或授权回调 URL）。不将重新认证参数视为所有权问题已解决。

54. 维护者一次性在安全环境生成/保管独立 PKCS12 密钥并配置 CHEEMS_SIGNING_P12_B64、CHEEMS_SIGNING_PASSWORD（Actions secrets，非 Variables），别名 cheems-device；不要通过聊天发送密钥。显式候选构建发布公钥关联归档，首次仅需维护者部署；验证匹配后重跑候选。最终以全新安装的 Android 自动验证域名、未人工批准时实际 OAuth 回跳为验收，保留正版及家庭限制。现有临时签名的安装包不能直接被新签名覆盖，迁移前备份数据。

55. 维护者在可信本地终端（gh 已授权、JDK keytool、openssl）执行 bash runtime/setup_stable_signing.sh，一次性安全备份私钥；如已有 secrets 则不要运行该生成脚本。配置后触发显式候选并发布独立公开关联文件，重新构建。候选必须出现 CHEEMS_AUTOMATIC_APP_LINK_VERIFIED 才可归档；仍须 ARM64 实际登录和 1.21.1 世界。普通 CI 跳过自动链接验收。
