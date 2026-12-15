import 'package:path_provider/path_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_platform_confirm_dialog.dart';
import '../../../../common/widgets/app_platform_elevated_button.dart';
import '../../../../common/widgets/app_platform_text_button.dart';
import '../../../../common/widgets/app_platform_text_field.dart';
import '../../data/notifier/backup_account.dart';
import '../../data/notifier/delivery_day_notifier.dart';
import '../../data/repository/account_profile.dart';
import '../../data/notifier/cloud_backup.dart';
import 'cloud_backup_panel.dart';

class BackupAccountSheet extends ConsumerStatefulWidget {
  const BackupAccountSheet({super.key, this.showTitle = true});

  final bool showTitle;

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
    } on Exception {
      if (mounted) setState(() => _notice = context.localization.backupError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAccount(User user, CloudBackup? cloud) async {
    final strings = context.localization;
    final confirmed = await showAppConfirmDialog(
      context,
      message: strings.deleteAccountConfirm,
      confirmText: strings.deleteAccount,
      cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
    );
    if (!mounted || !confirmed) return;
    final email = user.email;
    final password = _password.text;
    if (email == null || password.isEmpty) {
      setState(() => _notice = strings.deletePasswordRequired);
      return;
    }
    final auth = ref.read(backupAuthProvider);
    final firestore = ref.read(backupFirestoreProvider);
    await _run(() async {
      final root = await getApplicationSupportDirectory();
      final profile = AccountProfile(root, user.uid);
      await profile.delete(
        reauthenticate: () async {
          await user.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: email, password: password),
          );
          await user.reload();
          if (auth.currentUser?.uid != user.uid || cloud?.busy == true) {
            throw const FormatException(
              'Account changed or a save is in progress.',
            );
          }
          await auth.currentUser!.getIdToken(true);
          if (auth.currentUser?.uid != user.uid || cloud?.busy == true) {
            throw const FormatException(
              'Account changed or a save is in progress.',
            );
          }
        },
        deleteCloud: () async {
          if (auth.currentUser?.emailVerified == true) {
            final save = firestore.collection('saves').doc(user.uid);
            await firestore.runTransaction((transaction) async {
              if ((await transaction.get(save)).exists) {
                transaction.delete(save);
              }
            });
          }
        },
        deleteIdentity: user.delete,
        suspendBackup: () => cloud?.checkpointChanged(),
      );
      if (mounted) _password.clear();
      return strings.deleteAccountDone;
    });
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
          if (widget.showTitle) ...[
            Text(
              strings.backupAccount,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(height: 12.h),
          ],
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
            AppPlatformTextField(
              controller: _password,
              hintText: strings.deletePassword,
              obscureText: true,
              enabled: !_busy,
            ),
            AppPlatformTextButton(
              text: strings.deleteAccount,
              onPressed: _busy ? null : () => _deleteAccount(user, cloud),
            ),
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
