import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/action_state.dart';
import '../../app/providers.dart';
import '../../data/local/account_namespace.dart';
import '../../domain/person.dart';
import '../../ui/engraving.dart';
import '../../ui/theme.dart';
import '../members/person_picture.dart';

/// Lets somebody change their name and picture. Returns whether they did.
Future<bool> showProfileSheet(
  BuildContext context,
  AccountNamespace account,
  Person me,
) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (_) => _ProfileSheet(account, me),
    ) ??
    false;

class _ProfileSheet extends ConsumerStatefulWidget {
  const _ProfileSheet(this.account, this.me);

  final AccountNamespace account;
  final Person me;

  @override
  ConsumerState<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends ConsumerState<_ProfileSheet>
    with ActionState<_ProfileSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.me.name);
  late Avatar? _avatar = widget.me.avatar;

  /// Whether anything was changed here.
  bool _isTouched = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!checkForm(_form)) return;
    final me = Person(name: normalizePersonName(_name.text)!, avatar: _avatar);
    final saved = await run(() => saveProfile(ref, widget.account, me));
    if (saved && mounted) Navigator.pop(context, true);
  }

  void _choose(Avatar? avatar) {
    HapticFeedback.selectionClick();
    _isTouched = true;
    setState(() => _avatar = avatar);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    ref.listen(meProvider(widget.account), (_, now) {
      // It was opened before the server had answered.
      if (now == null || _isTouched || busy) return;
      _name.text = now.name;
      setState(() => _avatar = now.avatar);
    });
    return Padding(
      // Stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _form,
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text('Username and picture', style: text.titleLarge),
                ),
                const SizedBox(height: 4),
                Text(
                  'Everyone in your shared books sees both.',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 20),
                TextFormField(
                  key: const Key('username'),
                  controller: _name,
                  enabled: !busy,
                  maxLength: maxPersonNameLength,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => _isTouched = true,
                  onFieldSubmitted: (_) => _save(),
                  validator: (value) => normalizePersonName(value ?? '') == null
                      ? (value ?? '').trim().length > maxPersonNameLength
                            ? 'Use a shorter username.'
                            : 'Enter a username.'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 20),
                Text('Picture', style: text.titleSmall),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final slot =
                        constraints.maxWidth / (constraints.maxWidth ~/ 76);
                    return Wrap(
                      runSpacing: 10,
                      children: [
                        _tile(
                          slot,
                          'Pattern',
                          null,
                          Seal(widget.account.uid, size: 60),
                        ),
                        for (final each in Avatar.values)
                          _tile(
                            slot,
                            each.label,
                            each,
                            AvatarPicture(each, size: 60),
                          ),
                      ],
                    );
                  },
                ),
                problemText(),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: busy ? null : _save,
                  child: Text(busy ? 'Saving…' : 'Save'),
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(double width, String label, Avatar? avatar, Widget picture) {
    final colors = PaisaColors.of(context);
    final isChosen = avatar == _avatar;
    final onTap = busy ? null : () => _choose(avatar);
    return Semantics(
      button: true,
      selected: isChosen,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: InkResponse(
          onTap: onTap,
          radius: 40,
          child: Center(
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isChosen
                          ? colors.brand
                          : colors.brand.withValues(alpha: 0),
                      width: 2.5,
                    ),
                  ),
                  child: picture,
                ),
                if (isChosen)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: colors.brand,
                      child: Icon(Icons.check, size: 15, color: colors.card),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
