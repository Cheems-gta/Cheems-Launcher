// Phase 5: verified local data -> credential-free launch preparation.
// Does not execute Minecraft or authorize any account.
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'catalog.dart';
import 'downloads.dart';
import 'game_install.dart';
import 'launch_preflight.dart';
import 'historical_assets.dart';
import 'microsoft_auth.dart';

class LaunchPlanFailure implements Exception {
  final String reason;
  final String? detail;
  const LaunchPlanFailure(this.reason,{this.detail});
  @override
  String toString() => 'LaunchPlanFailure: $reason';
}

class AndroidLaunchPlan {
  final String version, mainClass, gameDirectory, assetsDirectory, assetIndex;
  final int javaMajor;
  final List<String> portableClasspath, gameArgumentTemplates;
  final String? loggingConfig;
  AndroidLaunchPlan._({
    required this.version, required this.mainClass, required this.gameDirectory,
    required this.assetsDirectory, required this.assetIndex, required this.javaMajor,
    required List<String> portableClasspath, required List<String> gameArgumentTemplates,
    required this.loggingConfig,
  }) : portableClasspath = List.unmodifiable(portableClasspath),
      gameArgumentTemplates = List.unmodifiable(gameArgumentTemplates);

  // Online multiplayer requires a live Microsoft session.
  void requireVerifiedSession(VerifiedSession? session) {
    if (session == null || session.isExpired) {
      throw const LaunchPlanFailure('verified_live_session_required');
    }
  }

  List<String> argumentsFor(VerifiedSession session) {
    requireVerifiedSession(session);
    return _resolveArguments(session.offlineProfile,
        accessToken: session.accessTokenForLaunch(), clientId: session.clientId,
        xboxUserId: session.xboxUserId);
  }

  List<String> argumentsForOffline(OfflineGameProfile profile) => [
    ..._resolveArguments(profile, accessToken: '0', clientId: '', userType: 'legacy'),
    if (profile.demo) '--demo',
    if (profile.demo) '--disableMultiplayer',
    '--disableChat',
  ];

  Map<String,String> _fields(OfflineGameProfile profile, {
    required String accessToken, required String clientId, String? xboxUserId,
    String userType = 'msa',
  }) {
    return <String,String>{
      'user_properties':'{}', 'auth_player_name':profile.playerName, 'auth_uuid':profile.profileId,
      'auth_access_token':accessToken, 'clientid':clientId,
      'version_name':version, 'version_type':byVersionId[version]?.kind ?? 'release',
      if (historicalGames.contains(version)) ...{
        'game_assets':'$gameDirectory/resources',
        'auth_session':'0',
      }, 'user_type':userType,
      'game_directory':gameDirectory, 'assets_root':assetsDirectory,
      'assets_index_name':assetIndex, if (xboxUserId != null) 'auth_xuid':xboxUserId,
    };
  }

  // The Android host uses HMCLCore to expand these verified templates.
  // No token is serialized in the plan, intent, profile list or logs.
  Map<String,Object> androidArguments(VerifiedSession? session, OfflineGameProfile? offline, {String loader = ''}) {
    if (offline == null) requireVerifiedSession(session);
    if (loader.isNotEmpty && (!launchTargets(version).containsKey(loader) || !standaloneVersions.contains(version))) throw const LaunchPlanFailure('不支持此加载器');
    final fields = offline != null ? _fields(offline, accessToken:'0', clientId:'', userType:'legacy')
          : _fields(session!.offlineProfile, accessToken:session.accessTokenForLaunch(),
              clientId:session.clientId, xboxUserId:session.xboxUserId);
    if (loader.isNotEmpty) fields['game_directory'] = '$gameDirectory-$loader';
    return {
      'instance': fields['game_directory']!,
      'loader': loader,
      'templates': gameArgumentTemplates,
      'mode': offline?.kind.name ?? 'online',
      'fields': fields,
    };
  }

  List<String> _resolveArguments(OfflineGameProfile profile, {
    required String accessToken, required String clientId, String? xboxUserId,
    String userType = 'msa',
  }) {
    final fields = _fields(profile, accessToken:accessToken, clientId:clientId,
        xboxUserId:xboxUserId, userType:userType);
    final values = <String>[];
    for (var i = 0; i < gameArgumentTemplates.length; i++) {
      final template = gameArgumentTemplates[i];
      if (template == '--xuid' && xboxUserId == null &&
          i + 1 < gameArgumentTemplates.length && gameArgumentTemplates[i+1] == r'${auth_xuid}') {
        i++;
        continue;
      }
      values.add(template.replaceAllMapped(RegExp(r'\$\{([^}]+)\}'),
          (m) => fields[m.group(1)] ?? (throw const LaunchPlanFailure('missing_argument'))));
    }
    return values;
  }

  @override
  String toString() => 'AndroidLaunchPlan($version, Java $javaMajor, credentials excluded)';
}

const _allowedGameFields = {
  'user_properties', 'auth_player_name', 'version_name', 'game_directory', 'assets_root',
  'assets_index_name', 'auth_uuid', 'auth_access_token', 'clientid',
  'auth_xuid', 'user_type', 'version_type',
};
const _disabledFeatures = {
  'is_demo_user', 'has_custom_resolution', 'has_quick_plays_support',
  'is_quick_play_singleplayer', 'is_quick_play_multiplayer', 'is_quick_play_realms',
};

Future<AndroidLaunchPlan> prepareAndroidLaunchPlan(GameVersion version, Directory root, {
  void Function(int,int)? onProgress,
}) async {
  final status = await inspectLocalGame(version, root,onProgress:onProgress);
  if (!status.dataReady) throw LaunchPlanFailure('game_data_not_verified',detail:status.message);
  final id = safeVersionId(version.id);
  final canonicalRoot = await root.resolveSymbolicLinks();
  final file = File('$canonicalRoot/versions/$id/$id.json');
  if (await file.length() > 8 * 1024 * 1024) {
    throw const LaunchPlanFailure('metadata_too_large');
  }
  final bytes = await file.readAsBytes();
  if (sha1.convert(bytes).toString() != version.sha1.toLowerCase()) {
    throw const LaunchPlanFailure('metadata_changed');
  }
  final details = VersionDetails.parse(bytes, id);
  final requiredMajor = details.javaMajor ?? 8;
  final java25 = java25Games.contains(id);
  final compatible = compatibilityGames.contains(id)
      ? const {8,16,17}.contains(requiredMajor) : requiredMajor == 17 || requiredMajor == 21;
  if (!standaloneVersions.contains(id) || (java25 ? requiredMajor != 25 : !compatible)) {
    throw LaunchPlanFailure('该版本要求 Java $requiredMajor，当前内置 Java 21。请从支持的版本列表选择。');
  }
  final historical = historicalGames.contains(id);
  final expectedMain = wrapperProfiles.contains(id) ? 'net.minecraft.launchwrapper.Launch'
      : rubyProfiles.contains(id) ? 'com.mojang.rubydung.RubyDung'
      : classicProfiles.contains(id) ? 'com.mojang.minecraft.RubyDung'
      : 'net.minecraft.client.main.Main';
  if (details.mainClass != expectedMain) {
    throw const LaunchPlanFailure('当前运行层仅支持原版 Minecraft 游戏入口。');
  }
  final metadata = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final plan = AndroidGamePlan.parse(bytes);
  final paths = <String>[];
  // Use Mojang's verified Java modules with the bundled Android native libraries.
  for (final item in plan.libraries) {
    paths.add('$canonicalRoot/' + safeInstallPath(item.path));
  }
  paths.add('$canonicalRoot/versions/$id/$id.jar');
  final index = metadata['assetIndex'] as Map<String,dynamic>;
  final arguments = metadata['arguments'];
  final gameArgs = arguments is Map ? arguments['game'] :
      (metadata['minecraftArguments'] as String?)?.trim().split(RegExp(r'\s+'));
  if (gameArgs is! List) {
    throw const LaunchPlanFailure('unsupported_game_arguments');
  }
  final templates = <String>[];
  for (final arg in gameArgs) {
    if (arg is String) {
      templates.add(arg);
    } else if (arg is Map && arg['rules'] is List) {
      // This first target disables all known optional features.
      final rules = arg['rules'] as List;
      if (rules.isEmpty || rules.any((r) => r is! Map ||
          r['action'] != 'allow' || r['features'] is! Map ||
          (r['features'] as Map).isEmpty ||
          (r['features'] as Map).entries.any((e) =>
            !_disabledFeatures.contains(e.key) || e.value != true))) {
        throw const LaunchPlanFailure('unsupported_conditional_game_argument');
      }
    } else {
      throw const LaunchPlanFailure('invalid_game_argument');
    }
  }
  if (historical) {
    // The earliest clients take only the name and session. The host verifies
    // this internal directory pair before removing it from RubyDung's args.
    if (rubyProfiles.contains(id) || classicProfiles.contains(id)) {
      templates.addAll(['--gameDir',r'${game_directory}']);
    }
    final target = Directory('$canonicalRoot/instances/$id/resources');
    await prepareHistoricalAssets(Directory(canonicalRoot), target, plan.index);
  }
  final placeholders = RegExp(r'\$\{([^}]+)\}');
  for (final arg in templates) {
    if (arg.contains('\u0000') || arg.length > 4096 ||
        placeholders.allMatches(arg).any((m) => !_allowedGameFields.contains(m.group(1)) &&
            !(historical && const {'auth_session','game_assets'}.contains(m.group(1))))) {
      throw const LaunchPlanFailure('unknown_game_argument_placeholder');
    }
  }
  if (!historical && (!templates.contains('--accessToken') ||
      !templates.contains(r'${auth_access_token}') ||
      !templates.contains(r'${auth_uuid}'))) {
    throw const LaunchPlanFailure('required_auth_arguments_missing');
  }
  return AndroidLaunchPlan._(
    version:id, mainClass:details.mainClass, javaMajor:java25 ? 25 : 21,
    gameDirectory:'$canonicalRoot/instances/$id',
    assetsDirectory:'$canonicalRoot/assets', assetIndex:safeVersionId(index['id'] as String),
    portableClasspath:paths, gameArgumentTemplates:templates,
    loggingConfig:plan.logging == null ? null : '$canonicalRoot/' + plan.logging!.path,
  );
}
