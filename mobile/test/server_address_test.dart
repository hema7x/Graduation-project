import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:urban_ai/core/api.dart';
import 'package:urban_ai/core/app_state.dart';
import 'package:urban_ai/main.dart';

void main() {
  testWidgets('the server address is saved only when the server answers', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await app.load();
    final client = MockClient((request) async => request.url.host == '192.168.1.5' ? http.Response('[]', 200) : http.Response('', 404));

    await http.runWithClient(() async {
      await tester.pumpWidget(const UrbanApp());
      await tester.ensureVisible(find.text('Server address'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Server address'));
      await tester.pumpAndSettle();

      final field = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField));
      await tester.enterText(field, '192.168.1.9:3000');
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(find.textContaining('did not answer'), findsOneWidget);
      expect(app.server, isNull);

      await tester.enterText(field, '192.168.1.5:3000');
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(serverUrl, 'http://192.168.1.5:3000');
    }, () => client);
  });
}
