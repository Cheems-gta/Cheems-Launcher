import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'microsoft_auth.dart';

class BrowserSignIn {
  static const _id = String.fromEnvironment('CHEEMS_MICROSOFT_CLIENT_ID');
  static const available = _id != '';
  static VerifiedSession? _session;
  static bool _inProgress = false;
  static const _offlineProfileKey = 'verified_offline_profile_v1';

  static VerifiedSession? get session {
    if (_session?.isExpired == true) return null;
    return _session;
  }

  static VerifiedSession? _renewing;
  static Future<VerifiedSession>? _pending;

  static Future<VerifiedSession?> forLaunch() async {
    final current = _session;
    if (current == null) return null;
    if (current.expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 2)))) return current;
    if (!current.canRefresh) {
      if (!current.isExpired) return current;
      _session = null;
      throw const AuthFailure('reauthorization_required');
    }
    if (identical(_renewing, current)) return await _pending!;
    _renewing = current;
    final pending = _renew(current);
    _pending = pending;
    try {
      return await pending;
    } finally {
      if (identical(_pending, pending)) {
        _pending = null;
        _renewing = null;
      }
    }
  }

  static Future<VerifiedSession> _renew(VerifiedSession previous) async {
    final client = http.Client();
    try {
      final next = await MicrosoftAuth(client:client, clientId:_id).refresh(previous);
      if (!identical(previous, _session)) throw const AuthFailure('account_changed');
      _session = next;
      return next;
    } on AuthFailure catch (e) {
      if (identical(previous, _session) && const {
        'refresh_http_400','refresh_http_401','refresh_identity_changed',
        'java_ownership_not_verified','xbox_identity_mismatch',
      }.contains(e.reason)) _session = null;
      rethrow;
    } finally {
      client.close();
    }
  }

  // Trial is an explicit, in-memory selection. A stale v1 trial flag must
  // never override the cached owner when starting the app offline.
  static OfflineGameProfile? _trial;
  static const _aliases = 'cheems_local_names_v2';
  static const _selected = 'cheems_selected_nickname_v2';
  // Unprefixed selections may be legacy aliases bound to the owner's UUID.
  static const _independent = 'local:';
  static const _trialNames = 'cheems_trial_names_v1';
  static final validName = RegExp(r'^[A-Za-z0-9_]{3,16}$');

  static OfflineGameProfile? verifiedProfile(SharedPreferences prefs) =>
      OfflineGameProfile.restore(prefs.getString(_offlineProfileKey));

  static List<String> localNames(SharedPreferences prefs, {bool trial = false}) {
    final names = <String,String>{};
    for (final name in [
      if (trial) prefs.getString('launcher_local_profile') ?? '',
      ...?prefs.getStringList(trial ? _trialNames : _aliases),
    ]) {
      if (validName.hasMatch(name)) names.putIfAbsent(name.toLowerCase(), () => name);
    }
    return names.values.toList(growable:false);
  }

  // Launcher identity is independent of game entitlement.
  static String? localPlayer(SharedPreferences prefs) {
    final value = prefs.getString(_selected);
    if (value == null) return null;
    final name = value.startsWith(_independent) ? value.substring(_independent.length) : value;
    return localNames(prefs).contains(name) ? name : null;
  }

  static Future<OfflineGameProfile> selectLocal(SharedPreferences prefs, String name) async {
    final selected = await saveName(prefs, name);
    if (!await prefs.setString(_selected, '$_independent$selected')) {
      throw const AuthFailure('offline_profile_save_failed');
    }
    _session = null;
    _trial = null;
    return OfflineGameProfile.local(selected);
  }

  static OfflineGameProfile? offlineProfile(SharedPreferences prefs) {
    if (_trial != null) return _trial;
    final name = localPlayer(prefs);
    final selection = prefs.getString(_selected);
    if (selection != null && name == null) return null;
    final owned = verifiedProfile(prefs);
    if (name == null) return owned;
    if (selection!.startsWith(_independent) || owned == null) return OfflineGameProfile.local(name);
    return owned.withNickname(name);
  }

  static Future<String> saveName(SharedPreferences prefs, String name, {bool trial = false}) async {
    if (!validName.hasMatch(name)) throw const AuthFailure('invalid_local_name');
    final names = localNames(prefs, trial:trial);
    final selected = names.where((s) => s.toLowerCase() == name.toLowerCase()).firstOrNull ?? name;
    if (!await prefs.setStringList(trial ? _trialNames : _aliases,
        [selected,...names.where((n) => n != selected)])) {
      throw const AuthFailure('offline_profile_save_failed');
    }
    return selected;
  }

  static Future<OfflineGameProfile> selectTrial(SharedPreferences prefs, String name) async {
    final selected = await saveName(prefs, name, trial:true);
    _session = null;
    return _trial = OfflineGameProfile.trial(selected);
  }

  static Future<OfflineGameProfile> switchToOffline(SharedPreferences prefs, {String? nickname}) async {
    final owned = verifiedProfile(prefs);
    if (owned == null) throw const AuthFailure('verified_profile_unavailable');
    final selected = nickname == null ? null : await saveName(prefs, nickname);
    final ok = selected == null ? await prefs.remove(_selected) : await prefs.setString(_selected, selected);
    if (!ok) throw const AuthFailure('offline_profile_save_failed');
    _session = null;
    _trial = null;
    return selected == null ? owned : owned.withNickname(selected);
  }

  static void endTrial() { _trial = null; }

  static Future<void> signOut(SharedPreferences preferences) async {
    _session = null;
    _trial = null;
    if (!await preferences.remove(_offlineProfileKey) || !await preferences.remove(_selected)) {
      throw const AuthFailure('offline_profile_remove_failed');
    }
  }

  static Future<void> signIn(BuildContext context) async {
    if (!available) throw const AuthFailure('application_registration_required');
    if (_inProgress) throw const AuthFailure('authorization_in_progress');
    _inProgress = true;
    final client = http.Client();
    try {
      final auth = MicrosoftAuth(client: client, clientId: _id);
      final result = await showDialog<Object>(
        context: context, barrierDismissible: false,
        builder: (_) => _DeviceLoginDialog(auth: auth),
      );
      if (result is AuthFailure) throw result;
      if (result is! VerifiedSession) throw const AuthFailure('authorization_cancelled');
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.remove(_selected) ||
          !await preferences.setString(_offlineProfileKey, result.offlineProfile.encode())) {
        throw const AuthFailure('offline_profile_save_failed');
      }
      _trial = null;
      _session = result;
    } finally {
      client.close();
      _inProgress = false;
    }
  }
}

class _DeviceLoginDialog extends StatefulWidget {
  final MicrosoftAuth auth;
  const _DeviceLoginDialog({required this.auth});
  @override
  State<_DeviceLoginDialog> createState() => _DeviceLoginDialogState();
}

class _DeviceLoginDialogState extends State<_DeviceLoginDialog> {
  DeviceAuthorization? attempt;
  bool cancelled = false;
  String? error, browserError, supportReference;
  String stage = 'device_code';
  static const stages = <String, String>{
    'device_code': '申请微软设备码',
    'device_token': '等待微软授权及令牌',
    'xbox': 'Xbox Live 身份认证',
    'xsts': 'Xbox 游戏服务授权',
    'minecraft': '获取 Minecraft 令牌',
    'ownership': '验证 Java 版所有权',
    'profile': '读取 Minecraft 玩家档案',
    'session': '建立游戏会话',
  };

  void updateStage(String value) {
    if (mounted && !cancelled && stages.containsKey(value)) {
      setState(() => stage = value);
    }
  }
  @override
  void initState() {
    super.initState();
    run();
  }

  Future<void> run() async {
    try {
      final code = await widget.auth.beginDevice();
      if (!mounted || cancelled) return;
      setState(() { attempt = code; stage = 'device_token'; });
      final session = await widget.auth.completeDevice(code,
        onStage: updateStage,
        cancelled: () => cancelled || !mounted);
      updateStage('session');
      if (mounted && !cancelled) Navigator.of(context).pop(session);
    } on AuthFailure catch (e) {
      if (mounted && !cancelled) setState(() {
        error = e.reason;
        supportReference = e.correlationVector;
      });
    } catch (_) {
      if (mounted && !cancelled) setState(() => error = '${stage}_unexpected_error');
    }
  }

  Future<void> openMicrosoft() async {
    final uri = attempt?.verificationUri;
    if (uri == null) return;
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) setState(() => browserError = '无法打开浏览器，请手动访问上方微软网址。');
  }

  @override
  void dispose() {
    cancelled = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = attempt;
    final stageIndex = stages.keys.toList().indexOf(stage);
    final stageLabel = stages[stage]!;
    final errorMessage = switch (error) {
      'xsts_http_401' => 'Xbox 拒绝授权，未提供具体原因（xsts_http_401）。微软网页授权已完成。',
      'xsts_401_2148916233' => '该微软账号还没有 Xbox 玩家档案。请先在 Xbox 官网创建玩家代号，再回来登录。',
      'xsts_401_2148916238' => 'Xbox 要求家庭授权。请让家庭组织者在微软家庭设置中检查此账号的 Xbox 访问权限，再重新登录。',
      'xsts_401_2148916235' => 'Xbox 服务在该账号所在地区不可用（2148916235）。',
      'minecraft_http_403' => 'Minecraft 服务拒绝授权（minecraft_http_403）。请维护者核对应用审核与当前客户端 ID。',
      'profile_http_404' => 'Minecraft 玩家档案不存在（profile_http_404）。请在官方 Minecraft 网站检查正版游戏与玩家档案。',
      'java_ownership_not_verified' => '暂未确认 Java 版所有权（java_ownership_not_verified）。请检查已购买的账号。',
      'device_token_tls_error' => '微软令牌服务的安全连接失败。请检查手机系统时间、系统证书及网络连接后重试；不要关闭证书验证。',
      'invalid_device_token_response' => '微软令牌服务响应格式异常，请重新登录。',
      'device_token_request_failed' => '令牌请求发生未识别异常，尚不能确定原因（device_token_request_failed）。',
      'device_token_timeout' => '向微软获取令牌多次超时。请检查网络后重新登录。',
      'device_token_connection_error' => '多次连接微软令牌服务失败。请检查网络后重新登录。',
      final reason? => '授权未完成（$reason）。关闭后可重新尝试。',
      null => null,
    };
    return AlertDialog(
      title: const Text('微软设备码登录'),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('阶段 ${stageIndex + 1}/${stages.length}：$stageLabel',
            style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          if (errorMessage != null) ...[
            Text(errorMessage),
            SelectableText('错误码：$error'),
            if (supportReference != null) SelectableText('Xbox 请求编号：$supportReference'),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(
                text: ['stage=$stage', 'error=$error', if (supportReference != null) 'ms-cv=$supportReference'].join('\n'))),
              icon: const Icon(Icons.copy), label: const Text('复制诊断信息（不含令牌或设备码）')),
          ]
          else if (code == null) const Row(children: [
            SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 12), Expanded(child: Text('正在向微软请求设备码…')),
          ])
          else if (stage != 'device_token') ...[
            LinearProgressIndicator(value: (stageIndex + 1) / stages.length),
            const SizedBox(height: 8),
            const Text('微软已返回令牌，正在完成游戏认证。无需再次输入设备码。'),
          ]
          else ...[
            const Text('仅在你本人发起的登录中，前往微软官网输入此码。请勿分享设备码。'),
            const SizedBox(height: 8),
            SelectableText(code.userCode, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            SelectableText(code.verificationUri.toString()),
            Wrap(spacing: 8, children: [
              TextButton.icon(onPressed: () => Clipboard.setData(ClipboardData(text: code.userCode)),
                icon: const Icon(Icons.copy), label: const Text('复制设备码')),
              FilledButton.icon(onPressed: openMicrosoft,
                icon: const Icon(Icons.open_in_browser), label: const Text('打开微软官网')),
            ]),
            if (browserError != null) Text(browserError!),
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
            const Text('完成微软授权后手动回到启动器即可。正在自动等待授权与正版验证…'),
          ],
        ],
      )),
      actions: [TextButton(onPressed: () {
        cancelled = true;
        Navigator.of(context).pop(error == null ? null : AuthFailure(error!, correlationVector: supportReference));
      }, child: Text(error == null ? '取消' : '关闭'))],
    );
  }
}
