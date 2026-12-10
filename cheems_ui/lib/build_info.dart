const launcherVersion = 'cheems.18 · 自研运行层';
const buildSha = String.fromEnvironment('BUILD_SHA', defaultValue: 'local');
String get shortBuildSha => buildSha.length > 7 ? buildSha.substring(0,7) : buildSha;
