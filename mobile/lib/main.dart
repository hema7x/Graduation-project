import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_state.dart';
import 'core/theme.dart';
import 'screens/home.dart';
import 'screens/login.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  await app.load();
  runApp(const UrbanApp());
}

class UrbanApp extends StatefulWidget {
  const UrbanApp({super.key});

  @override
  State<UrbanApp> createState() => _UrbanAppState();
}

class _UrbanAppState extends State<UrbanApp> {
  final _navigator = GlobalKey<NavigatorState>();
  bool _signedIn = app.session != null;
  String _lang = app.lang;

  @override
  void initState() {
    super.initState();
    app.addListener(_onChange);
  }

  @override
  void dispose() {
    app.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final signedIn = app.session != null;
    // Leave the open pages, so the home page under them is shown.
    if (signedIn != _signedIn) _navigator.currentState?.popUntil((route) => route.isFirst);
    _signedIn = signedIn;
    setState(() {});
    if (_lang != app.lang) {
      _lang = app.lang;
      // Every text on the open pages has to be written again. Typed text is kept.
      void rebuild(Element element) {
        element.markNeedsBuild();
        element.visitChildren(rebuild);
      }
      (context as Element).visitChildren(rebuild);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Urban AI',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigator,
        locale: Locale(app.lang),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(dark: app.dark, arabic: app.arabic),
        // A new key, so each user starts from the first page.
        home: app.session == null ? const LoginPage() : HomePage(key: ValueKey(app.user['id'])),
      );
}
