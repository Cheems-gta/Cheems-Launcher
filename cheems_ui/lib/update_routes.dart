import 'dart:async';
import 'dart:convert';
import 'dart:io';

// Pinned at build time. A downloaded manifest cannot change the owner or host.
const updateRepo = String.fromEnvironment('CHEEMS_GITEE_REPO', defaultValue: 'Cheemsvery/cheems-updates');
const updateBranch = String.fromEnvironment('CHEEMS_GITEE_BRANCH', defaultValue: 'master');
const directManifest = 'https://updates.cheems.win/android.json';
const volumeSize = 80 * 1024 * 1024;

class GiteeUpdates {
  final String repository, branch;
  GiteeUpdates(this.repository, this.branch) {
    final segment = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,99}$');
    final parts = repository.split('/');
    if (parts.length != 2 || !parts.every(segment.hasMatch) || !segment.hasMatch(branch)) {
      throw const FormatException('Gitee 更新仓库配置无效');
    }
  }
  Uri get manifest => Uri.https('gitee.com', '/$repository/raw/$branch/android.json');
  Uri volume(String version, int index) {
    final number = (index + 1).toString().padLeft(3, '0');
    return Uri.https('gitee.com',
        '/$repository/releases/download/$version/Cheems-Launcher-$version.apk.$number');
  }

  bool accepts(Uri origin, Uri dest) {
    if (dest.scheme != 'https' || dest.port != 443 || dest.userInfo.isNotEmpty ||
        dest.hasFragment || dest.authority.contains('@')) return false;
    if (origin == manifest) {
      return dest.host == 'raw.giteeusercontent.com' &&
          dest.path.toLowerCase() == manifest.path.toLowerCase();
    }
    if (origin.host != 'gitee.com' ||
        !origin.path.startsWith('/$repository/releases/download/')) return false;
    // Gitee links a release to its numbered attachment before the CDN.
    final path = dest.path.toLowerCase();
    final segments = path.split('/');
    final samePart = segments.length == 7 &&
        path.startsWith('/${repository.toLowerCase()}/attach_files/') &&
        RegExp(r'^[0-9]+$').hasMatch(segments[4]) &&
        segments[5] == 'download' &&
        segments.last == origin.path.split('/').last.toLowerCase();
    return (dest.host == 'gitee.com' &&
            (samePart || path.startsWith('/${repository.toLowerCase()}/releases/'))) ||
        (dest.host == 'foruda.gitee.com' && dest.path.startsWith('/attach_file/'));
  }
}

Future<void> discard(HttpClientResponse response) =>
    response.listen((_) {}, onError: (_) {}).cancel();

Future<HttpClientResponse> fetchUpdate(HttpClient client, Uri origin,
    {String? range, GiteeUpdates? mirror}) async {
  if (origin.scheme != 'https' || origin.port != 443 || origin.userInfo.isNotEmpty ||
      origin.hasQuery || origin.hasFragment ||
      (mirror == null ? origin.host != 'updates.cheems.win' :
        origin != mirror.manifest && !mirror.accepts(origin, origin))) {
    throw const FormatException('更新来源无效');
  }
  var uri = origin;
  for (var hop = 0; hop <= 3; hop++) {
    final req = await client.getUrl(uri).timeout(const Duration(seconds: 12));
    req.followRedirects = false;
    req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    if (range != null) req.headers.set(HttpHeaders.rangeHeader, range);
    final response = await req.close().timeout(const Duration(seconds: 18));
    if (response.isRedirect) {
      await discard(response);
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (location == null || mirror == null || !mirror.accepts(origin, uri.resolve(location))) {
        throw const FormatException('更新服务跳转到了未经验证的地址');
      }
      uri = uri.resolve(location);
      continue;
    }
    if ((response.statusCode == 200 && (range == null || mirror != null)) ||
        (response.statusCode == 206 && range != null)) return response;
    await discard(response);
    throw HttpException('更新服务返回 HTTP ${response.statusCode}');
  }
  throw const FormatException('更新服务跳转次数过多');
}

Future<String> readManifest(HttpClient client, GiteeUpdates? mirror) async {
  final response = await fetchUpdate(client, mirror?.manifest ?? Uri.parse(directManifest),
      mirror: mirror);
  final bytes = <int>[];
  await for (final chunk in response.timeout(const Duration(seconds: 8))) {
    if (bytes.length + chunk.length > 8192) throw const FormatException('更新清单过大');
    bytes.addAll(chunk);
  }
  return utf8.decode(bytes);
}

// Some release servers ignore Range and send the entire volume on resume.
// Discard only the already saved prefix of this volume, never the whole APK.
Stream<List<int>> volumeBytes(Stream<List<int>> input, int skip, int expected) async* {
  var remaining = expected;
  await for (final bytes in input) {
    if (bytes.length > remaining) throw const HttpException('分卷大小不匹配');
    remaining -= bytes.length;
    if (skip >= bytes.length) {
      skip -= bytes.length;
    } else {
      yield skip == 0 ? bytes : bytes.sublist(skip);
      skip = 0;
    }
  }
  if (remaining != 0 || skip != 0) throw const HttpException('分卷提前中断');
}
