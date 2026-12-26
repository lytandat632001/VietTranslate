import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viet_translate/main.dart';
import 'package:viet_translate/features/auth/account.dart';
import 'package:viet_translate/l10n/strings.dart';
import 'package:viet_translate/workspace.dart';

void main() {
  testWidgets('Unconfigured Firebase cannot unlock Home', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final account = await Account.open();
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(child: VietTranslate(account, prefs)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chưa cấu hình Firebase'), findsOneWidget);
    expect(find.byType(Workspace), findsNothing);
    await tester.tap(find.text('Mẫu câu nhanh'));
    await tester.pumpAndSettle();
    expect(find.text('Could you repeat that?'), findsOneWidget);
    expect(find.byType(Workspace), findsNothing);
  });
  testWidgets(
    'Six locale home screens fit 320dp and original draft is retained',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final locale in languages.values) {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              locale: locale,
              supportedLocales: languages.values,
              localizationsDelegates: const [
                Strings.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: Workspace(logout: () async {}),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byType(FilledButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.forum_outlined));
      await tester.pumpAndSettle();
      expect(find.text('你学汉语多久了？'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.pause));
      await tester.pump(const Duration(seconds: 11));
      expect(find.text('你觉得汉语难学吗？'), findsNothing);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('你觉得汉语难学吗？'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Nói chậm chút');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Nói chậm chút'), findsOneWidget);
      expect(find.text('可以说慢一点吗？'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.dark_mode_outlined));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'IP 192.168.1.1');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      expect(find.text('IP 192.168.1.1'), findsOneWidget);
    },
  );
}
