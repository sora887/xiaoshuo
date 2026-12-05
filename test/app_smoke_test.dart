import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:xingqiong_wenku/core/app_state.dart';
import 'package:xingqiong_wenku/pages/home_page.dart';
import 'package:xingqiong_wenku/pages/search_page.dart';
import 'package:xingqiong_wenku/widgets/iso_shelf.dart';

void main() {
  testWidgets('home renders discovery shelf and view toggle works',
      (tester) async {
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

    expect(find.byType(IsoShelf), findsOneWidget);
    await tester.tap(find.byTooltip('切换紧凑视图'));
    await tester.pumpAndSettle();
    expect(find.byType(IsoShelf), findsNothing);
    await tester.tap(find.byTooltip('显示书架'));
    await tester.pumpAndSettle();
    expect(find.byType(IsoShelf), findsOneWidget);
  });

  testWidgets('search page renders input without layout exceptions',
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
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
