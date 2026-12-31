import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The language, the theme and the signed-in user. The whole app listens to it.
class AppState extends ChangeNotifier {
  late SharedPreferences _prefs;
  String lang = 'en';
  bool dark = false;
  bool sessionExpired = false;
  Map<String, dynamic>? session;

  /// The server the user chose on this phone.
  String? server;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    lang = _prefs.getString('lang') ?? 'en';
    dark = _prefs.getBool('dark') ?? false;
    server = _prefs.getString('server');
    final saved = _prefs.getString('session');
    if (saved == null) return;
    final data = jsonDecode(saved) as Map<String, dynamic>;
    if (DateTime.parse(data['expiresAt']).isAfter(DateTime.now())) {
      session = data;
    } else {
      await _prefs.remove('session');
    }
  }

  bool get arabic => lang == 'ar';
  String? get token => session?['accessToken'];
  Map<String, dynamic> get user => session!['user'];
  String get role => session?['user']['role'] ?? 'CITIZEN';

  void setLang(String value) {
    lang = value;
    _prefs.setString('lang', value);
    notifyListeners();
  }

  void setServer(String value) {
    server = value;
    _prefs.setString('server', value);
    notifyListeners();
  }

  void toggleTheme() {
    dark = !dark;
    _prefs.setBool('dark', dark);
    notifyListeners();
  }

  void signIn(Map<String, dynamic> value) {
    session = value;
    sessionExpired = false;
    _prefs.setString('session', jsonEncode(value));
    notifyListeners();
  }

  void updateUser(Map<String, dynamic> user) => signIn({...session!, 'user': user});

  void signOut({bool expired = false}) {
    if (session == null) return;
    session = null;
    sessionExpired = expired;
    _prefs.remove('session');
    notifyListeners();
  }
}

final app = AppState();

/// Returns the text in the language of the app.
String t(String en, String ar) => app.arabic ? ar : en;

/// The name of a governorate in the language of the app.
String governorateName(Map<String, dynamic>? governorate) =>
    governorate == null ? '' : t(governorate['nameEn'], governorate['nameAr']);
