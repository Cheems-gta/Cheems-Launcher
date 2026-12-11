const standaloneAppName = 'Cheems 原生诊断版';
const launcherVersion = 'cheems.23';
const buildSha = String.fromEnvironment('BUILD_SHA', defaultValue: 'local');
String get shortBuildSha => buildSha.length > 7 ? buildSha.substring(0,7) : buildSha;
