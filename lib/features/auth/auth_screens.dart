import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_erasure.dart';
import '../../app/action_state.dart';
import '../../app/message_screen.dart';
import '../../app/providers.dart';
import '../../bootstrap/test_people.dart';
import '../../ui/entrances.dart';
import '../../ui/app_cover.dart';
import '../../ui/aurora.dart';
import '../../ui/google_button.dart';
import '../../ui/head.dart';
import '../../ui/status_mark.dart';
import '../../ui/theme.dart';

class SessionLoadingScreen extends StatelessWidget {
  const SessionLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const AppCover(message: 'Checking your account…');
}

/// The cover of the app, above a form on phones and beside it on wide screens.
class _CoverPage extends StatelessWidget {
  const _CoverPage({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: deviceBars(context),
    child: Scaffold(
      backgroundColor: HeadColors.night,
      body: Stack(
        children: [
          const Positioned.fill(child: Aurora()),
          LayoutBuilder(
            builder: (context, constraints) {
              final form = Align(
                alignment: Alignment.topCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ),
              );
              if (constraints.maxWidth < 880) {
                final view = MediaQuery.sizeOf(context).height;
                // Not from the space that is left, which a keyboard changes.
                final cover = (view * 0.28).clamp(140.0, 232.0);
                final top = MediaQuery.paddingOf(context).top;
                // What scrolls passes below the time, not under it.
                return SafeArea(
                  bottom: false,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _Cover(minHeight: cover),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: max(0, view - cover - top),
                          ),
                          child: Sheet(
                            child: SafeArea(top: false, child: form),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Row(
                children: [
                  Expanded(child: _Cover(minHeight: constraints.maxHeight)),
                  Expanded(
                    child: ColoredBox(
                      color: PaisaColors.of(context).page,
                      child: SafeArea(
                        child: Center(
                          child: SingleChildScrollView(child: form),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}

class _Cover extends StatelessWidget {
  const _Cover({required this.minHeight});

  final double minHeight;

  @override
  Widget build(BuildContext context) => OnHead(
    child: SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: minHeight,
          minWidth: double.infinity,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
          child: Builder(
            builder: (context) => Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'PaisaBook',
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: BlurText(
                    'Your everyday Khata diary',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

const _minPasswordLength = 8;

class _SignInScreenState extends ConsumerState<SignInScreen>
    with ActionState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _registering = false;
  bool _readable = false;

  /// Google comes first. The way with an email is for those who want it.
  bool _byEmail = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _google() async {
    final asTest = ref.read(testPeopleProvider);
    if (asTest == null) {
      await run(ref.read(sessionRepositoryProvider).signInWithGoogle);
      return;
    }
    final person = await showDialog<TestPerson>(
      context: context,
      builder: (_) => const _TestPeople(),
    );
    if (person != null && mounted) await run(() => asTest(person));
  }

  void _choose({required bool byEmail}) => setState(() {
    _byEmail = byEmail;
    _registering = false;
    problem = null;
  });

  Future<void> _submit() async {
    if (!checkForm(_form)) return;
    final sessions = ref.read(sessionRepositoryProvider);
    // This page is gone by the time the email is on its way.
    final mail = ref.read(verificationMailProvider.notifier);
    await run(() async {
      if (!_registering) {
        mail.record(sent: null);
        return sessions.signIn(_email.text, _password.text);
      }
      final sent = await sessions.register(_email.text, _password.text);
      mail.record(sent: sent);
    });
  }

  Future<void> _reset() async {
    if (_validateEmail(_email.text) != null) {
      setState(() => problem = 'Enter your email address first.');
      return;
    }
    final sent = await run(
      () => ref.read(sessionRepositoryProvider).sendPasswordReset(_email.text),
    );
    if (sent && mounted) {
      showNote(
        ref.read(testVerificationProvider) == null
            ? 'If this email has an account, a reset link is on its way.'
            : 'This local test version sends no email. Create a new account '
                  'instead.',
      );
    }
  }

  static String? _validateEmail(String? value) =>
      RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch((value ?? '').trim())
      ? null
      : 'Enter a valid email address.';

  String? _validatePassword(String? value) {
    if ((value ?? '').isEmpty) return 'Enter your password.';
    return _registering && value!.length < _minPasswordLength
        ? 'Use at least $_minPasswordLength characters.'
        : null;
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
    child: AutofillGroup(
      child: _CoverPage(
        children: [
          Semantics(
            header: true,
            child: Text(
              _registering ? 'Create your account' : 'Sign in to PaisaBook',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 24),
          if (ref.watch(accountErasureProvider).isDone) ...[
            Semantics(
              liveRegion: true,
              child: const Row(
                children: [
                  StatusMark(Mark.done),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text('Your account and all its data are deleted.'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
          if (!_byEmail) ..._first(context) else ..._byEmailForm(context),
        ],
      ),
    ),
  );

  List<Widget> _first(BuildContext context) => [
    GoogleButton(onPressed: busy ? null : _google),
    if (ref.watch(testPeopleProvider) != null) ...[
      const SizedBox(height: 10),
      Text(
        'This local test version has no connection to Google. You choose a '
        'made-up person instead.',
        style: Theme.of(context).textTheme.bodySmall,
        textAlign: TextAlign.center,
      ),
    ],
    problemText(),
    const SizedBox(height: 12),
    TextButton(
      onPressed: busy ? null : () => _choose(byEmail: true),
      child: const Text('Use email and password'),
    ),
  ];

  List<Widget> _byEmailForm(BuildContext context) => [
    TextFormField(
      controller: _email,
      enabled: !busy,
      validator: _validateEmail,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      autofillHints: const [AutofillHints.email],
      decoration: const InputDecoration(labelText: 'Email'),
    ),
    const SizedBox(height: 16),
    TextFormField(
      controller: _password,
      enabled: !busy,
      validator: _validatePassword,
      obscureText: !_readable,
      onFieldSubmitted: (_) => _submit(),
      autofillHints: [
        _registering ? AutofillHints.newPassword : AutofillHints.password,
      ],
      decoration: InputDecoration(
        labelText: 'Password',
        helperText: _registering
            ? 'At least $_minPasswordLength characters'
            : null,
        suffixIcon: IconButton(
          onPressed: () => setState(() => _readable = !_readable),
          icon: Icon(
            _readable
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
          tooltip: _readable ? 'Hide password' : 'Show password',
        ),
      ),
    ),
    problemText(),
    const SizedBox(height: 24),
    FilledButton(
      onPressed: busy ? null : _submit,
      child: Text(
        busy
            ? 'Please wait…'
            : _registering
            ? 'Create account'
            : 'Sign in',
      ),
    ),
    const SizedBox(height: 8),
    if (!_registering)
      TextButton(
        onPressed: busy ? null : _reset,
        child: const Text('Forgot password?'),
      ),
    TextButton(
      onPressed: busy
          ? null
          : () => setState(() {
              _registering = !_registering;
              problem = null;
            }),
      child: Text(
        _registering ? 'I already have an account' : 'Create an account',
      ),
    ),
    TextButton(
      onPressed: busy ? null : () => _choose(byEmail: false),
      child: const Text('Continue with Google instead'),
    ),
  ];
}

/// Stands in for the page of Google in the local test version.
class _TestPeople extends StatelessWidget {
  const _TestPeople();

  @override
  Widget build(BuildContext context) {
    final colors = PaisaColors.of(context);
    return AlertDialog(
      title: const Text('Choose a made-up person'),
      contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final person in testPeople)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: colors.brandSoft,
                  foregroundColor: colors.onBrandSoft,
                  child: Text(person.name.characters.first),
                ),
                title: Text(person.name),
                subtitle: Text(person.about ?? person.email),
                onTap: () => Navigator.pop(context, person),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen>
    with ActionState<VerifyEmailScreen>, WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Whoever comes back has probably just opened the link.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || busy) return;
    if (ref.read(testVerificationProvider) != null) return;
    unawaited(_checkQuietly());
  }

  Future<void> _checkQuietly() async {
    try {
      await ref.read(sessionRepositoryProvider).refreshVerification();
    } on Object {
      // Nobody asked for it. The button says what is wrong.
      return;
    }
  }

  Future<void> _check() async {
    var verified = false;
    final done = await run(
      () async => verified = await ref
          .read(sessionRepositoryProvider)
          .refreshVerification(),
    );
    if (done && !verified && mounted) {
      setState(
        () => problem = 'Not verified yet. Open the link in the email first.',
      );
    }
  }

  Future<void> _resend() async {
    final mail = ref.read(verificationMailProvider.notifier);
    final sent = await run(
      () => ref.read(sessionRepositoryProvider).sendVerificationEmail(),
    );
    mail.record(sent: sent);
    if (sent && mounted) showNote('Verification email sent.');
  }

  Future<void> _verifyTest(Future<void> Function() verify) => run(() async {
    await verify();
    await ref.read(sessionRepositoryProvider).refreshVerification();
  });

  @override
  Widget build(BuildContext context) {
    final testVerification = ref.watch(testVerificationProvider);
    final wasSent = ref.watch(verificationMailProvider);
    final email = ref.watch(profileProvider)?.email ?? 'your address';
    return _CoverPage(
      children: [
        Semantics(
          header: true,
          child: Text(
            'Verify your email',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          testVerification == null
              ? switch (wasSent) {
                  true =>
                    'We sent an email to $email. Open the link in it, then come '
                        'back here. It can take a few minutes. If you cannot '
                        'find it, look in your spam folder.',
                  false =>
                    'Your account is ready, but the email to $email could not be '
                        'sent. Press “Send the email again”.',
                  null =>
                    'Open the link in the email to $email, then come back here. '
                        'It may be in your spam folder. If there is none, press '
                        '“Send the email again”.',
                }
              : 'This is a local test version, so no email is sent. Press the '
                    'button to verify this account.',
        ),
        problemText(),
        const SizedBox(height: 24),
        if (testVerification != null)
          FilledButton(
            onPressed: busy ? null : () => _verifyTest(testVerification),
            child: const Text('Verify now'),
          )
        else ...[
          FilledButton(
            onPressed: busy ? null : _check,
            child: const Text('I have verified my email'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: busy ? null : _resend,
            child: const Text('Send the email again'),
          ),
        ],
        TextButton(
          onPressed: busy
              ? null
              : () => run(ref.read(sessionRepositoryProvider).signOut),
          child: const Text('Use a different account'),
        ),
      ],
    );
  }
}

class SessionErrorScreen extends ConsumerWidget {
  const SessionErrorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MessageScreen(
    mark: Mark.attention,
    title: 'We could not check your account',
    message: 'Your books are locked. Anything saved on this device is kept.',
    actionLabel: 'Try again',
    onAction: () => ref.invalidate(sessionProvider),
  );
}
