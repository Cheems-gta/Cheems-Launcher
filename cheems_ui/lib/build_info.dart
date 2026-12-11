const standaloneAppName = 'Cheems 游戏测试版';
const launcherVersion = 'cheems.20';
const buildSha = String.fromEnvironment('BUILD_SHA', defaultValue: 'local');
String get shortBuildSha => buildSha.length > 7 ? buildSha.substring(0,7) : buildSha;
