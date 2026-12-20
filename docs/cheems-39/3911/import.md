# 39.11 本地 Mod 导入检查

参考 [HMCL ModManager](https://github.com/HMCL-dev/HMCL/blob/c5d204bb10c29da0a1f90621b559ebf9cf3207d0/HMCLCore/src/main/java/org/jackhuang/hmcl/addon/mod/ModManager.java) 按加载器选择声明文件并按身份归类的思路。Cheems 在已有的实例目录内独立实现冲突检查，未复制上游实现。已有 HMCL 组件的许可与署名保持不变。

导入和重新启用均检查当前游戏版本、当前加载器下已启用的顶层文件。能明确读出相同 ID 时给出两个文件名，批量失败只撤回本批新增文件。停用文件不会占用 ID。不会加载 Mod 类，也不会在启动时改动已有目录。

Fabric 和 Legacy Fabric 使用原有检查。Quilt 优先读取 quilt_loader.id，再对只有 Fabric 声明的文件读取 Fabric ID。旧 Forge 读取 mcmod.info，现代 Forge 和 NeoForge 读取常见的 [[mods]] 单行 modId。LiteLoader 以明确的 name 作提示依据。声明读取上限为 512 KiB。不解析任意 TOML 表达式、动态注解和嵌套 Mod，未知格式留给加载器判定。MT 等外部工具直接写入的文件不会触发导入检查。

host/test/ModCollisionCheck.java 覆盖单文件、同批冲突、旧文件保留、停用后换版本和重新启用冲突。另有 ModImportCheck、ModLibraryCheck 覆盖基础导入与依赖。此改动没有替换游戏使用的 Java、图形或启动参数。旧版 Forge 初始化异常和高版本渲染问题仍需单独验证。
