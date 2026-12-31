import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/theme.dart';
import 'common.dart';

/// The page around the sign-in, register and password forms.
class AuthPage extends StatelessWidget {
  const AuthPage({super.key, required this.title, this.subtitle, required this.children});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              color: navy,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 12, 48),
                  child: IconTheme(
                    data: const IconThemeData(color: Colors.white),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Colors.white),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [Expanded(child: AppLogo()), ThemeSwitch(), LanguageSwitch()]),
                          const SizedBox(height: 16),
                          Text(t('A better city starts with you.', 'المدينة الأفضل تبدأ بيك.'),
                              style: appText(fontSize: 24, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(title, style: appText(fontSize: 22, fontWeight: FontWeight.w800)),
                          if (subtitle != null)
                            Text(subtitle!, style: TextStyle(color: Palette.of(context).muted, fontSize: 14)),
                          const SizedBox(height: 20),
                          ...children,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.apartment, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Text('Urban AI', style: appText(fontSize: 18, fontWeight: FontWeight.w800)),
        ],
      );
}
