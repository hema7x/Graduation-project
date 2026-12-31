import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../core/labels.dart';
import '../core/theme.dart';

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.borderColor, this.onTap});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Material(
      color: color ?? palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor ?? palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class CardTitle extends StatelessWidget {
  const CardTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: appText(fontSize: 16, fontWeight: FontWeight.w700));
}

/// A small rounded label, for example the status of a report.
class Pill extends StatelessWidget {
  const Pill(this.text, this.color, {super.key, this.dot = false});

  Pill.status(String status, {super.key}) : text = statusLabel(status), color = statusColor(status), dot = true;

  final String text;
  final Color color;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shown = dark ? Color.lerp(color, Colors.white, 0.45)! : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: dark ? 0.25 : 0.1), borderRadius: BorderRadius.circular(99)),
      child: Text(dot ? '● $text' : text, style: appText(color: shown, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class IconBox extends StatelessWidget {
  const IconBox(this.icon, this.color, {super.key});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: color, size: 22),
      );
}

enum NoticeType { error, warning, success, info }

/// A message inside the page.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.type = NoticeType.error});

  final String text;
  final NoticeType type;

  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      NoticeType.error => danger,
      NoticeType.warning => const Color(0xFFB45309),
      NoticeType.success => const Color(0xFF047857),
      NoticeType.info => const Color(0xFF1D4ED8),
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: dark ? 0.22 : 0.08),
          border: Border.all(color: color.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text, style: TextStyle(color: dark ? Color.lerp(color, Colors.white, 0.65) : color, fontSize: 14)),
      ),
    );
  }
}

/// A text field with its label above it, as on the website.
class LabeledField extends StatefulWidget {
  const LabeledField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.hint,
    this.password = false,
    this.required = true,
    this.enabled = true,
    this.leftToRight = false,
    this.keyboard,
    this.validator,
    this.maxLength,
    this.lines = 1,
    this.autofill,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final bool password;
  final bool required;
  final bool enabled;
  final bool leftToRight;
  final TextInputType? keyboard;
  final String? Function(String value)? validator;
  final int? maxLength;
  final int lines;
  final String? autofill;
  final VoidCallback? onSubmitted;

  @override
  State<LabeledField> createState() => _LabeledFieldState();
}

class _LabeledFieldState extends State<LabeledField> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(widget.label, required: widget.required && widget.enabled),
        TextFormField(
          controller: widget.controller,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          initialValue: widget.initialValue,
          enabled: widget.enabled,
          obscureText: widget.password && !_show,
          keyboardType: widget.keyboard,
          maxLength: widget.maxLength,
          maxLines: widget.lines,
          textDirection: widget.leftToRight || widget.password ? TextDirection.ltr : null,
          textAlign: (widget.leftToRight || widget.password) && app.arabic ? TextAlign.right : TextAlign.start,
          autofillHints: widget.autofill == null ? null : [widget.autofill!],
          autocorrect: !widget.password && !widget.leftToRight,
          style: TextStyle(color: widget.enabled ? palette.text : palette.muted, fontSize: 15),
          onFieldSubmitted: (_) => widget.onSubmitted?.call(),
          decoration: InputDecoration(
            hintText: widget.hint,
            fillColor: widget.enabled ? null : palette.soft,
            errorMaxLines: 3,
            suffixIcon: !widget.password
                ? null
                : IconButton(
                    tooltip: _show ? t('Hide password', 'إخفاء كلمة السر') : t('Show password', 'إظهار كلمة السر'),
                    icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                    onPressed: () => setState(() => _show = !_show),
                  ),
          ),
          validator: (value) {
            final text = value ?? '';
            if (widget.required && text.trim().isEmpty) return t('This field is required', 'الخانة دي مطلوبة');
            return text.isEmpty ? null : widget.validator?.call(text);
          },
        ),
      ],
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(TextSpan(
          text: text,
          style: appText(fontSize: 14, fontWeight: FontWeight.w500),
          children: [if (required) const TextSpan(text: ' *', style: TextStyle(color: danger))],
        )),
      );
}

/// Loads the governorates and lets the user choose one.
class GovernorateField extends StatefulWidget {
  const GovernorateField({super.key, required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  State<GovernorateField> createState() => _GovernorateFieldState();
}

class _GovernorateFieldState extends State<GovernorateField> {
  List<dynamic> _governorates = [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final list = await api('/governorates');
      if (mounted) setState(() => _governorates = list);
    } on ApiError {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FieldLabel(t('Governorate', 'المحافظة'), required: true),
          DropdownButtonFormField<int>(
            // The chosen value is applied again when the list arrives.
            key: ValueKey(_governorates.length),
            initialValue: _governorates.isEmpty ? null : widget.value,
            isExpanded: true,
            hint: Text(t('Choose', 'اختار')),
            items: [
              for (final g in _governorates) DropdownMenuItem(value: g['id'] as int, child: Text(governorateName(g))),
            ],
            onChanged: widget.onChanged,
            validator: (value) => value == null ? t('Choose a governorate', 'اختار المحافظة') : null,
          ),
          if (_failed)
            TextButton(onPressed: _load, child: Text(t('Could not load the governorates. Try again', 'المحافظات ما حمّلتش. حاول تاني'))),
        ],
      );
}

/// A photo of a report. A tap shows it in full.
class ReportPhoto extends StatelessWidget {
  const ReportPhoto(this.url, {super.key, this.width, this.height, this.fit = BoxFit.cover});

  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final empty = Container(
      width: width,
      height: height,
      color: palette.soft,
      child: Icon(Icons.image_not_supported_outlined, color: palette.muted),
    );
    if (url == null) return ClipRRect(borderRadius: BorderRadius.circular(12), child: empty);

    Widget image(BoxFit fit, {double? width, double? height}) => Image.network(
          photoAddress(url!),
          width: width,
          height: height,
          fit: fit,
          // The photo storage may not allow the browser to read the file, only to show it.
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, _, _) => empty,
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => GestureDetector(
            onTap: () => Navigator.pop(context),
            child: InteractiveViewer(child: Center(child: image(BoxFit.contain))),
          ),
        ),
        child: image(fit, width: width, height: height),
      ),
    );
  }
}

/// Loads data and shows a spinner, an error with a retry button, or the page. Pulling down loads it again.
class DataPage<T> extends StatefulWidget {
  const DataPage({super.key, required this.load, required this.builder, this.refreshEvery});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  /// For pages that other people change while they are open.
  final Duration? refreshEvery;

  @override
  State<DataPage<T>> createState() => _DataPageState<T>();
}

class _DataPageState<T> extends State<DataPage<T>> {
  T? _data;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    final every = widget.refreshEvery;
    if (every != null) _timer = Timer.periodic(every, (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await widget.load();
      if (mounted) setState(() { _data = data; _error = null; });
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null && _error == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (_error != null) ...[
            Notice(_error!),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () { setState(() => _error = null); _load(); },
              child: Text(t('Try again', 'حاول تاني')),
            ),
            const SizedBox(height: 12),
          ],
          if (data != null) widget.builder(context, data, _load),
        ],
      ),
    );
  }
}

class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
        style: TextButton.styleFrom(foregroundColor: IconTheme.of(context).color),
        onPressed: () => app.setLang(app.arabic ? 'en' : 'ar'),
        child: Text(app.arabic ? 'EN' : 'عربي'),
      );
}

class ThemeSwitch extends StatelessWidget {
  const ThemeSwitch({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: app.dark ? t('Light mode', 'الوضع الفاتح') : t('Dark mode', 'الوضع الليلي'),
        onPressed: app.toggleTheme,
        icon: Icon(app.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      );
}

void showMessage(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text, style: const TextStyle(color: Colors.white)), backgroundColor: navy, behavior: SnackBarBehavior.floating));

/// A small title with a value under it.
class InfoItem extends StatelessWidget {
  const InfoItem(this.label, this.value, {super.key, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(color: Palette.of(context).muted, fontSize: 12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: small),
        Text(value, style: appText(fontWeight: FontWeight.w700)),
        if (hint != null) Text(hint!, style: small),
      ],
    );
  }
}

/// The page width on a tablet or a computer.
class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child));
}

/// Opens a page above the current one, with a back button.
Future<void> openPage(BuildContext context, String Function() title, Widget child) => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          // A builder, so the title follows the language.
          appBar: AppBar(title: Builder(builder: (_) => Text(title()))),
          body: SafeArea(top: false, child: PageWidth(child: child)),
        ),
      ),
    );

/// A few choices in one row, with one of them chosen.
class ChoiceTabs extends StatelessWidget {
  const ChoiceTabs({super.key, required this.options, required this.value, required this.onChanged});

  final Map<String, String> options;
  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: palette.soft, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          for (final MapEntry(key: option, value: label) in options.entries)
            Expanded(
              child: Semantics(
                selected: option == value,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: option == value ? palette.card : null,
                    foregroundColor: option == value ? palette.link : palette.muted,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => onChanged(option),
                  child: Text(label, style: const TextStyle(fontSize: 13)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Choices that take more than one row when they are long.
class ChoicePills extends StatelessWidget {
  const ChoicePills({super.key, required this.options, required this.value, required this.onChanged});

  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final MapEntry(key: option, value: label) in options.entries)
          ChoiceChip(
            label: Text(label),
            selected: option == value,
            showCheckmark: false,
            labelStyle: appText(fontSize: 13, fontWeight: FontWeight.w600, color: option == value ? Colors.white : palette.text),
            selectedColor: brand,
            backgroundColor: palette.card,
            side: BorderSide(color: option == value ? brand : palette.border),
            shape: const StadiumBorder(),
            onSelected: (_) => onChanged(option),
          ),
      ],
    );
  }
}

/// Runs requests with the buttons disabled, and keeps the error to show it.
mixin Requests<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;

  /// Returns true when the request succeeds.
  Future<bool> run(Future<void> Function() request) async {
    setState(() { busy = true; error = null; });
    try {
      await request();
      return true;
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.message);
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

/// Asks before a change, runs it, and stays open with the message if it fails. Returns true when it is done.
Future<bool> confirmRequest(BuildContext context,
        {required String title, required String name, required String text, required String action, bool dangerous = false, required Future<void> Function() request}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmRequest(title: title, name: name, text: text, action: action, dangerous: dangerous, request: request),
    ) ??
    false;

class _ConfirmRequest extends StatefulWidget {
  const _ConfirmRequest({required this.title, required this.name, required this.text, required this.action, required this.dangerous, required this.request});

  final String title, name, text, action;
  final bool dangerous;
  final Future<void> Function() request;

  @override
  State<_ConfirmRequest> createState() => _ConfirmRequestState();
}

class _ConfirmRequestState extends State<_ConfirmRequest> with Requests {
  Future<void> _submit() async {
    if (await run(widget.request) && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text(widget.name, style: appText(fontWeight: FontWeight.w700)),
            Text(widget.text),
            if (error != null) Notice(error!),
          ],
        ),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text(t('Cancel', 'إلغاء'))),
          FilledButton(
            style: widget.dangerous ? FilledButton.styleFrom(backgroundColor: danger) : null,
            onPressed: busy ? null : _submit,
            child: Text(widget.action),
          ),
        ],
      );
}
