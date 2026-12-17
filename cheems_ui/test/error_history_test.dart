import 'package:cheems_launcher/error_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('win.cheems/game');
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('open, copy just one summary and confirm before clearing', (tester) async {
    await tester.binding.setSurfaceSize(const Size(700, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final summary = '游戏进程退出\n游戏实例 · 1.21.1\nNaNAndroid API 37';
    var clears = 0;
    String? copied;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'clearErrorHistory') {
        clears++;
        return [];
      }
      return [
        {'time': 1710000000000, 'summary': summary},
        {'time': 1700000000000, 'summary': '另一次报错'},
      ];
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    await tester.pumpWidget(const MaterialApp(home: ErrorHistoryPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('1.21.1'), findsOneWidget);
    await tester.tap(find.text('游戏进程退出'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制记录'));
    await tester.pumpAndSettle();
    expect(copied, endsWith('\n$summary'));
    expect(copied, isNot(contains('另一次报错')));
    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(clears, 0);
    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认清空'));
    await tester.pumpAndSettle();
    expect(clears, 1);
    expect(find.text('暂无报错记录'), findsOneWidget);
  });

  testWidgets('failed read is distinct from empty history and can be retried', (tester) async {
    var first = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (first) {
        first = false;
        throw PlatformException(code: 'history');
      }
      return [];
    });
    await tester.pumpWidget(const MaterialApp(home: ErrorHistoryPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('重试'));
    await tester.pumpAndSettle();
    expect(find.text('暂无报错记录'), findsOneWidget);
  });
}
