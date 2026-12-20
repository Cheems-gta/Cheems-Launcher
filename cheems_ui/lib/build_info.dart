const standaloneAppName = 'Cheems Launcher';
const launcherVersion = 'cheems.39.12';
const buildSha = String.fromEnvironment('BUILD_SHA', defaultValue: 'local');
String get shortBuildSha => buildSha.length > 7 ? buildSha.substring(0,7) : buildSha;
