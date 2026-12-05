import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/sync_service.dart';
import '../state/task_controller.dart';
import '../theme.dart';

class SyncPage extends ConsumerStatefulWidget {
  const SyncPage({super.key});
  @override
  ConsumerState<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends ConsumerState<SyncPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _svc = SyncService.instance;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await job();
    } on AuthException catch (e) {
      _message = e.message;
    } catch (_) {
      _message = 'Couldn’t connect. Check your internet and try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signIn() => _run(() async {
        await _svc.signIn(_email.text.trim(), _password.text);
        await ref.read(taskControllerProvider.notifier).syncNow();
      });

  Future<void> _create() => _run(() async {
        final r = await _svc.signUp(_email.text.trim(), _password.text);
        if (r.session == null) {
          _message = 'Check your email to confirm your account, then sign in.';
          return;
        }
        await ref.read(taskControllerProvider.notifier).syncNow();
      });

  Future<void> _syncNow() => _run(() async {
        await ref.read(taskControllerProvider.notifier).syncNow();
        _message = _svc.lastError == null
            ? 'Up to date'
            : 'Couldn’t sync. Your tasks are safe on this phone. Try again when you’re online.';
      });

  Future<void> _signOut() => _run(_svc.signOut);

  InputDecoration _dec(Palette p, String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: p.secondary),
        filled: true,
        fillColor: p.fill,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final signedIn = _svc.signedIn;
    final ready = _email.text.trim().isNotEmpty && _password.text.length >= 6;
    final body = TextStyle(fontSize: 16, height: 1.4, color: p.secondary);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        title:
            const Text('Sync', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          if (!signedIn) ...[
            Text(
              'Optional. Sign in on each phone to keep the same tasks on all of them. '
              'lel works fully without an account.',
              style: body,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              onChanged: (_) => setState(() {}),
              decoration: _dec(p, 'Email'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              onChanged: (_) => setState(() {}),
              decoration: _dec(p, 'Password (6 or more characters)'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: p.content,
                  foregroundColor: p.bg,
                  minimumSize: const Size.fromHeight(50)),
              onPressed: ready && !_busy ? _signIn : null,
              child: const Text('Sign in'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: p.content,
                  minimumSize: const Size.fromHeight(48)),
              onPressed: ready && !_busy ? _create : null,
              child: const Text('Create account'),
            ),
          ] else ...[
            Text(_svc.email ?? '',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(
              'Reminders are scheduled on each phone separately. A phone picks up '
              'new tasks when lel is opened on it.',
              style: body,
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: p.content,
                  foregroundColor: p.bg,
                  minimumSize: const Size.fromHeight(50)),
              onPressed: _busy ? null : _syncNow,
              child: const Text('Sync now'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: p.content,
                  minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : _signOut,
              child: const Text('Sign out'),
            ),
            Text('Tasks stay on this phone after you sign out.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: p.secondary)),
          ],
          if (_message != null) ...[
            const SizedBox(height: 16),
            Text(_message!, style: TextStyle(fontSize: 15, color: p.content)),
          ],
        ],
      ),
    );
  }
}
