import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:xingqiong_wenku/core/app_state.dart';
import 'package:xingqiong_wenku/models/search_report.dart';
import 'package:xingqiong_wenku/pages/home_page.dart';
import 'package:xingqiong_wenku/pages/search_page.dart';

void main() {
  testWidgets('home renders discovery entry points', (tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child:
            MaterialApp(theme: state.theme.material(), home: const HomePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('星穹文库'), findsOneWidget);
    expect(find.textContaining('搜索书名 / 作者'), findsOneWidget);
    expect(find.textContaining('在线源'), findsWidgets);
  });

  testWidgets('search page renders input and starts with empty state',
      (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
            theme: state.theme.material(), home: const SearchPage()),
      ),
    );
    await tester.pumpAndSettle();
    // 搜索栏使用 widgets 层的 EditableText（绕开 Material TextField 在
    // 部分 ROM 上的构建期 null check）。
    expect(find.byType(EditableText), findsOneWidget);
    expect(find.text('输入关键词开始搜索'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('search stream reports local source and closes', () async {
    final state = AppState();
    final updates = <SearchUpdate>[];
    await state.searchStream('不存在的书xyz').forEach(updates.add);
    expect(updates.any((u) => u.sourceId == 'local'), isTrue);
    expect(updates.first.status, isNot(SearchStatus.loading));
  });
}
