  const core = MethodChannel('win.cheems/fcl');
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(agreementKey) != true) throw const LaunchPlanFailure('请先阅读并同意启动器协议');
  final loader = activeLoader(prefs,version.id);
  final revision = activeRevision(prefs,version.id);
  final selected = loader.isEmpty ? '' : revision.isEmpty ? loaderVersions(version.id,loader).first : revision;
  progress('校验游戏与加载器');
  final id = await core.invokeMethod<String>('resolveForLaunch', {
    'version': version.id, 'loader': loader, 'revision': selected,
  });
  if (!active()) return;
  if (id == null || activeLoader(prefs,version.id)!=loader || activeRevision(prefs,version.id)!=revision) {
    throw const LaunchPlanFailure('所选组件已变更，请重新开始游戏');
  }
  // Re-read the account after installation. Never send a token to the installer.
  final session = BrowserSignIn.session;
  if (offlineProfile == null) {
    if (session == null || session.isExpired) throw const LaunchPlanFailure('请重新登录');
  } else {
    final current = BrowserSignIn.offlineProfile(prefs);
    if (current == null || current.kind != offlineProfile.kind ||
        current.profileId != offlineProfile.profileId || current.playerName != offlineProfile.playerName ||
        session != null) throw const LaunchPlanFailure('档案已变更，请重新开始游戏。');
  }
  final player = offlineProfile ?? session!.offlineProfile;
  progress('正在启动 Minecraft');
  await core.invokeMethod<void>('launch', {
    'version':id, 'profileId':player.profileId, 'name':player.playerName,
    'demo':player.demo,
    if (offlineProfile == null) ...{
      'clientId':session!.clientId, if (session.xboxUserId != null) 'xuid':session.xboxUserId,
      'token':session!.accessTokenForLaunch(), 'expires':session!.expiresAt.millisecondsSinceEpoch,
    },
    'scenery':sceneryId(prefs.getString(sceneryKey)),
    'compatibilityGraphics':prefs.getBool(graphicsKey(version.id)) ?? false,
  });
