import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../cloud_backup/application/cloud_backup_providers.dart';
import '../../cloud_backup/presentation/cloud_backup_section.dart';
import '../../entitlements/presentation/plan_section.dart';
import '../../shared/presentation/widgets.dart' show PageBody;
import '../../sync/presentation/sync_section.dart';
import '../application/account_deletion_providers.dart';
import '../application/auth_providers.dart';
import '../application/auth_service.dart';
import 'delete_account_section.dart';
import 'privacy_notice.dart';

/// Where Settings → Account lives.
const accountPath = '/settings/account';

/// What to tell the user about [problem], in words.
String authProblemMessage(AuthProblem problem) => switch (problem) {
  AuthProblem.invalidEmail => "That doesn't look like an email address.",
  AuthProblem.wrongCode =>
    'That code is wrong or has expired. Check it, or send a new code.',
  AuthProblem.tooManyAttempts =>
    'Too many tries for now. Wait a few minutes, then try again.',
  AuthProblem.offline =>
    "Couldn't reach the server. Check your connection and try again.",
  AuthProblem.server =>
    'Something went wrong on our side. Try again in a while.',
  AuthProblem.sessionEnded => 'You were signed out. Sign in again.',
};

/// Settings → Account (M5.1b, ACCOUNT_AND_AUTHENTICATION §1–2): the
/// privacy notice, then signing in with a code sent by email; once signed
/// in, who is signed in, signing out, the plan (M6.2, PlanSection), sync
/// (M5.3b, SyncSection), cloud backup (M5.6b) and deleting the account
/// (M5.7).
/// Signing in alone links and uploads nothing; turning sync on does.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(authServiceProvider);
    final account = ref.watch(signedInAccountProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: PageBody(
        maxWidth: 720,
        child: service == null
            ? const _NoBackend()
            : switch (account) {
                AsyncData(value: final a?) => _SignedIn(account: a),
                AsyncData() || AsyncError() => _SignIn(service: service),
                _ => const Center(child: CircularProgressIndicator()),
              },
      ),
    );
  }
}

/// A build without a backend (ADR-043). Settings hides the way here; the
/// page only shows if reached by its address.
class _NoBackend extends StatelessWidget {
  const _NoBackend();

  @override
  Widget build(BuildContext context) => const EmptyState(
    icon: Symbols.phone_android_rounded,
    title: 'No accounts in this copy',
    message:
        'This copy of Centsy has no accounts. Everything works on this '
        'device without one.',
  );
}

class _SignedIn extends ConsumerWidget {
  const _SignedIn({required this.account});

  final SignedInAccount account;

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: 'Sign out?',
        message:
            'Your data stays on this device, and you can sign in again at '
            'any time. Sync, if it is on, pauses until you do.',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final service = ref.read(authServiceProvider);
    // Signing out never fails on this device (the server is told when it
    // can be), so there is no failure to report.
    await service?.signOut();
    if (context.mounted) {
      showToast(context, 'Signed out', tone: ToastTone.success);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Signed in',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Symbols.account_circle_rounded,
                    size: IconSizes.lg,
                    color: c.primary,
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(child: Text(account.email, style: t.titleMedium)),
                ],
              ),
              const SizedBox(height: Space.lg),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: () => _signOut(context, ref),
                  icon: const Icon(Symbols.logout_rounded),
                  label: const Text('Sign out'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.lg),
        const PlanSection(),
        const SizedBox(height: Space.lg),
        SyncSection(account: account),
        // Cloud backup needs the backend's storage (M5.6b).
        if (ref.watch(cloudBackupServiceProvider) != null) ...[
          const SizedBox(height: Space.lg),
          const CloudBackupSection(),
        ],
        if (ref.watch(accountDeletionServiceProvider) != null) ...[
          const SizedBox(height: Space.lg),
          DeleteAccountSection(account: account),
        ],
      ],
    );
  }
}

enum _Stage { notice, email, code }

/// Signing in: the privacy notice, the email address, then the code.
class _SignIn extends StatefulWidget {
  const _SignIn({required this.service});

  final AuthService service;

  @override
  State<_SignIn> createState() => _SignInState();
}

class _SignInState extends State<_SignIn> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  var _stage = _Stage.notice;
  var _busy = false;

  /// The address the code was sent to.
  String? _sentTo;

  /// Shown under the field ([AuthProblem.invalidEmail],
  /// [AuthProblem.wrongCode]) or below it (the rest).
  AuthProblem? _problem;
  String? _fieldError;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
      _fieldError = null;
    });
    try {
      await action();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.problem case AuthProblem.invalidEmail || AuthProblem.wrongCode) {
          _fieldError = authProblemMessage(e.problem);
        } else {
          _problem = e.problem;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() => _run(() async {
    final email = normalizeEmail(_email.text);
    if (email == null) {
      throw const AuthFailure(AuthProblem.invalidEmail);
    }
    await widget.service.sendCode(email);
    if (!mounted) return;
    setState(() {
      _sentTo = email;
      _stage = _Stage.code;
      _code.clear();
    });
  });

  Future<void> _resendCode() => _run(() async {
    await widget.service.sendCode(_sentTo!);
    _code.clear();
    if (mounted) showToast(context, 'New code sent to $_sentTo');
  });

  Future<void> _verify() => _run(() async {
    final code = normalizeCode(_code.text);
    if (code == null) {
      if (mounted) {
        setState(() => _fieldError = 'Enter the code from the email.');
      }
      return;
    }
    final account = await widget.service.verifyCode(_sentTo!, code);
    // The account page replaces this one when the sign-in is announced.
    if (mounted) {
      showToast(
        context,
        'Signed in as ${account.email}',
        tone: ToastTone.success,
      );
    }
  });

  void _changeEmail() => setState(() {
    _stage = _Stage.email;
    _problem = null;
    _fieldError = null;
  });

  @override
  Widget build(BuildContext context) => switch (_stage) {
    _Stage.notice => _notice(context),
    _Stage.email => _emailStep(context),
    _Stage.code => _codeStep(context),
  };

  Widget _notice(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return SectionCard(
      title: PrivacyNotice.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(PrivacyNotice.intro, style: t.bodyMedium),
          for (final p in PrivacyNotice.points) ...[
            const SizedBox(height: Space.lg),
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(p.icon, size: IconSizes.md, color: c.textSecondary),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.heading, style: t.titleSmall),
                        const SizedBox(height: Space.xs),
                        Text(
                          p.body,
                          style: t.bodyMedium?.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: Space.xl),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton(
              onPressed: () => setState(() => _stage = _Stage.email),
              child: const Text(PrivacyNotice.agree),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emailStep(BuildContext context) => SectionCard(
    title: 'Sign in or create an account',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "We'll email you a code. There's no password.",
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Space.lg),
        TextField(
          controller: _email,
          autofocus: true,
          enabled: !_busy,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          textInputAction: TextInputAction.send,
          maxLength: 254,
          buildCounter: nearLimitCounter,
          decoration: InputDecoration(
            labelText: 'Email address',
            errorText: _fieldError,
          ),
          onSubmitted: (_) => _sendCode(),
        ),
        _ProblemText(_problem),
        const SizedBox(height: Space.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _BusyButton(
            label: 'Send code',
            busy: _busy,
            onPressed: _sendCode,
          ),
        ),
      ],
    ),
  );

  Widget _codeStep(BuildContext context) => SectionCard(
    title: 'Enter your code',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'We sent a code to $_sentTo. It may take a minute to arrive; '
          'check your spam folder if it does not.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Space.lg),
        TextField(
          controller: _code,
          autofocus: true,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d\s-]')),
          ],
          maxLength: 14,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: 'Code',
            errorText: _fieldError,
            // Hidden, not nearLimitCounter: the limit is 14, so a counter
            // would show from the first digit.
            counterText: '',
          ),
          onSubmitted: (_) => _verify(),
        ),
        _ProblemText(_problem),
        const SizedBox(height: Space.lg),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _BusyButton(label: 'Sign in', busy: _busy, onPressed: _verify),
            TextButton(
              onPressed: _busy ? null : _resendCode,
              child: const Text('Send a new code'),
            ),
            TextButton(
              onPressed: _busy ? null : _changeEmail,
              child: const Text('Use a different email'),
            ),
          ],
        ),
      ],
    ),
  );
}

/// A problem that is not about what was typed, read out when it appears.
class _ProblemText extends StatelessWidget {
  const _ProblemText(this.problem);

  final AuthProblem? problem;

  @override
  Widget build(BuildContext context) {
    final p = problem;
    if (p == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: Semantics(
        liveRegion: true,
        child: Text(
          authProblemMessage(p),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: context.centsy.error),
        ),
      ),
    );
  }
}

class _BusyButton extends StatelessWidget {
  const _BusyButton({
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? Semantics(
            label: '$label, working',
            child: const SizedBox.square(
              dimension: IconSizes.sm,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : Text(label),
  );
}
