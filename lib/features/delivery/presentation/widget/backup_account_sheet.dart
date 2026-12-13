import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_platform_elevated_button.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../common/widgets/app_platform_text_field.dart';
import '../../data/notifier/backup_account.dart';
import '../../data/notifier/delivery_day_notifier.dart';
import 'cloud_backup_panel.dart';

class BackupAccountSheet extends ConsumerStatefulWidget {
  const BackupAccountSheet({super.key});

  @override
  ConsumerState<BackupAccountSheet> createState() => _BackupAccountSheetState();
}

class _BackupAccountSheetState extends ConsumerState<BackupAccountSheet> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final notice = await action();
      if (mounted) setState(() => _notice = notice);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final strings = context.localization;
      setState(
        () => _notice = switch (error.code) {
          'invalid-email' => strings.backupInvalidEmail,
          'invalid-credential' ||
          'wrong-password' ||
          'user-not-found' => strings.backupInvalidLogin,
          'weak-password' => strings.backupWeakPassword,
          'email-already-in-use' => strings.backupEmailInUse,
          _ => strings.backupError,
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final auth = ref.watch(backupAuthProvider);
    final account = ref.watch(backupUserProvider);
    final user = account.asData?.value;
    final cloud = user?.emailVerified == true
        ? ref.watch(gameSessionProvider).asData?.value.cloud
        : null;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20.w,
        20.h,
        20.w,
        20.h + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strings.backupAccount,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          SizedBox(height: 12.h),
          if (account.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (account.hasError)
            Text(strings.backupError)
          else if (user == null) ...[
            AppPlatformTextField(
              controller: _email,
              hintText: strings.backupEmail,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              enabled: !_busy,
            ),
            SizedBox(height: 8.h),
            AppPlatformTextField(
              controller: _password,
              hintText: strings.backupPassword,
              obscureText: true,
              enabled: !_busy,
            ),
            SizedBox(height: 12.h),
            AppPlatformElevatedButton(
              text: strings.backupSignIn,
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      await auth.signInWithEmailAndPassword(
                        email: _email.text.trim(),
                        password: _password.text,
                      );
                      if (mounted) _password.clear();
                      return null;
                    }),
            ),
            AppPlatformTextButton(
              text: strings.backupCreate,
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      final credential = await auth
                          .createUserWithEmailAndPassword(
                            email: _email.text.trim(),
                            password: _password.text,
                          );
                      if (mounted) _password.clear();
                      await credential.user!.sendEmailVerification();
                      return strings.backupLinkSent;
                    }),
            ),
            AppPlatformTextButton(
              text: strings.backupReset,
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      await auth.sendPasswordResetEmail(
                        email: _email.text.trim(),
                      );
                      return strings.backupResetSent;
                    }),
            ),
          ] else ...[
            Text(user.email ?? ''),
            if (!user.emailVerified) ...[
              Text(strings.backupVerify),
              AppPlatformTextButton(
                text: strings.backupRefresh,
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await user.reload();
                        await auth.currentUser?.getIdToken(true);
                        if (mounted) ref.invalidate(backupUserProvider);
                        return null;
                      }),
              ),
              AppPlatformTextButton(
                text: strings.backupResend,
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await user.sendEmailVerification();
                        return strings.backupLinkSent;
                      }),
              ),
            ],
            if (cloud != null) CloudBackupPanel(cloud),
            AppPlatformTextButton(
              text: strings.backupSignOut,
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      await auth.signOut();
                      return null;
                    }),
            ),
          ],
          if (_notice != null) Text(_notice!),
        ],
      ),
    );
  }
}
