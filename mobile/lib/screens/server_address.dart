import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/app_state.dart';
import '../widgets/common.dart';

/// Lets a phone find the server. Its address changes when the computer joins another network.
class ServerAddress extends StatefulWidget {
  const ServerAddress({super.key});

  @override
  State<ServerAddress> createState() => _ServerAddressState();
}

class _ServerAddressState extends State<ServerAddress> {
  final _form = GlobalKey<FormState>();
  final _address = TextEditingController(text: serverUrl);
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() { _busy = true; _failed = false; });
    final connected = await connectToServer(cleanServerAddress(_address.text)!);
    if (!mounted) return;
    if (connected) return Navigator.pop(context);
    setState(() { _busy = false; _failed = true; });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(t('Server address', 'عنوان السيرفر')),
        content: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              LabeledField(
                label: t('Address', 'العنوان'),
                controller: _address,
                leftToRight: true,
                keyboard: TextInputType.url,
                hint: '192.168.1.5:3000',
                validator: (value) => cleanServerAddress(value) == null ? t('This address is not correct', 'العنوان ده مش صحيح') : null,
                onSubmitted: _submit,
              ),
              if (_failed)
                Notice(t('Urban AI did not answer at this address. Check it, and that the phone and the computer are on the same Wi-Fi.',
                    'Urban AI ما ردّش على العنوان ده. راجعه، واتأكد إن الموبايل والكمبيوتر على نفس الـ Wi-Fi.')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(t('Cancel', 'إلغاء'))),
          FilledButton(onPressed: _busy ? null : _submit, child: Text(t('Connect', 'اتصال'))),
        ],
      );
}
