const standaloneAppName = 'Cheems 自研版';
const launcherVersion = 'cheems.19.1';
const buildSha = String.fromEnvironment('BUILD_SHA', defaultValue: 'local');
String get shortBuildSha => buildSha.length > 7 ? buildSha.substring(0,7) : buildSha;
