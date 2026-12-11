const standaloneAppName = 'Cheems 稳定性测试版';
const launcherVersion = 'cheems.22';
const buildSha = String.fromEnvironment('BUILD_SHA', defaultValue: 'local');
String get shortBuildSha => buildSha.length > 7 ? buildSha.substring(0,7) : buildSha;
