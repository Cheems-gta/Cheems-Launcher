import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:crypto/crypto.dart';
import '../lib/app_update.dart';
import '../lib/update_routes.dart';

class Headers extends Fake implements HttpHeaders {
  final map=<String,String>{};
  @override void set(String name,Object value,{bool preserveHeaderCase=false})=>map[name]=value.toString();
  @override String? value(String name)=>map[name];
  @override ContentType? get contentType=>ContentType.binary;
}
class Reply extends Stream<List<int>> implements HttpClientResponse {
  final Stream<List<int>> body;
  @override final int statusCode,contentLength;
  @override final Headers headers=Headers();
  Reply(this.body,this.statusCode,this.contentLength);
  @override bool get isRedirect=>false;
  @override StreamSubscription<List<int>> listen(void Function(List<int>)? data,
      {Function? onError,void Function()? onDone,bool? cancelOnError}) =>
    body.listen(data,onError:onError,onDone:onDone,cancelOnError:cancelOnError);
  @override dynamic noSuchMethod(Invocation i)=>super.noSuchMethod(i);
}
class Request extends Fake implements HttpClientRequest {
  final Uri uri;
  final Client client;
  Request(this.client,this.uri);
  @override final Headers headers=Headers();
  @override bool followRedirects=false;
  @override Future<HttpClientResponse> close() async {
    final range=headers.value('range');
    client.calls.add('${uri.host} $range');
    if(uri.host=='gitee.com') {
      if(client.fault) return Reply(Stream.fromIterable([[1,2]]),200,5);
      return Reply(Stream.fromIterable([[1,2],[3,4,5]]),200,5);
    }
    if (uri.host!='updates.cheems.win' || range!='bytes=2-4') throw StateError('Incorrect fallback');
    return Reply(Stream.value([3,4,5]),206,3)..headers.set('content-range','bytes 2-4/5');
  }
}
class Client extends Fake implements HttpClient {
  final bool fault;
  final calls=<String>[];
  Client(this.fault);
  @override Future<HttpClientRequest> getUrl(Uri uri) async=>Request(this,uri);
}
void main() {
  for (final fault in [true,false]) {
    test(fault?'resume a truncated Gitee volume on Cheems':'resume Gitee even if Range is ignored',() async {
      final tmp=Directory.systemTemp.createTempSync('mirror');
      addTearDown(()=>tmp.delete(recursive:true));
      final target=File('${tmp.path}/update.apk');
      final mirror=GiteeUpdates('cheems/updates','master');
      final data=AndroidUpdate.parse(jsonEncode({'version':'cheems.39.7','code':1411,
        'size':5,'sha256':sha256.convert([1,2,3,4,5]).toString(),'giteePartSize':volumeSize}),source:mirror);
      if(!fault) await data.partial(target).writeAsBytes([1,2]);
      final http=Client(fault);
      final transport=ReleaseTransport(data,http,(_){});
      await data.download(target,transport.fetch,(_){},retryDelay:Duration.zero);
      expect(await data.valid(target),true);
      expect(http.calls,fault?['gitee.com bytes=0-4','updates.cheems.win bytes=2-4']:['gitee.com bytes=2-4']);
    });
  }
}
