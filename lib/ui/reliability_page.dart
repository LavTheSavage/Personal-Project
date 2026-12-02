import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/notification_service.dart';
import '../theme.dart';

class ReliabilityPage extends StatefulWidget {
  const ReliabilityPage({super.key});
  @override
  State<ReliabilityPage> createState() => _ReliabilityPageState();
}

class _ReliabilityPageState extends State<ReliabilityPage>
    with WidgetsBindingObserver {
  ReliabilityStatus? _s;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // System settings screens return here, so re-read the state on resume.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final s = await NotificationService.instance.status();
    if (mounted) setState(() => _s = s);
  }

  Future<void> _ask(Permission perm) async {
    await perm.request();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final s = _s;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('Reminders',
            style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: s == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: [
                Text(
                  'Android can silence apps to save battery. These settings make '
                  'sure your reminders arrive on time. Lel does nothing in the '
                  'background between reminders, so the battery cost is negligible.',
                  style:
                      TextStyle(fontSize: 16, height: 1.4, color: p.secondary),
                ),
                const SizedBox(height: 16),
                _Item(
                  title: 'Notifications',
                  detail: 'Needed to show reminders at all.',
                  ok: s.notifications,
                  onTap: () => _ask(Permission.notification),
                ),
                _Item(
                  title: 'Exact timing',
                  detail:
                      'Lets Immediate and High reminders fire on the minute.',
                  ok: s.exact,
                  onTap: () => _ask(Permission.scheduleExactAlarm),
                ),
                _Item(
                  title: 'Unrestricted battery',
                  detail:
                      'Stops the system from delaying or dropping reminders.',
                  ok: s.battery,
                  onTap: () => _ask(Permission.ignoreBatteryOptimizations),
                ),
                const SizedBox(height: 24),
                Text(
                  'On Xiaomi, Oppo, Vivo and some Samsung phones, also allow '
                  'Autostart or background activity for Lel in system settings.',
                  style:
                      TextStyle(fontSize: 15, height: 1.4, color: p.secondary),
                ),
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(
                      foregroundColor: p.content,
                      alignment: Alignment.centerLeft),
                  onPressed: openAppSettings,
                  child: const Text('Open app settings'),
                ),
              ],
            ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(
      {required this.title,
      required this.detail,
      required this.ok,
      required this.onTap});
  final String title, detail;
  final bool ok;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Column(
      children: [
        Divider(height: 1, color: p.hairline),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 2),
                    Text(detail,
                        style: TextStyle(fontSize: 14, color: p.secondary)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ok
                  ? Row(children: [
                      Icon(Icons.check_rounded, size: 20, color: p.secondary),
                      const SizedBox(width: 4),
                      Text('On',
                          style: TextStyle(fontSize: 15, color: p.secondary)),
                    ])
                  : FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.content,
                        foregroundColor: p.bg,
                        minimumSize: const Size(72, 44),
                      ),
                      onPressed: onTap,
                      child: const Text('Allow'),
                    ),
            ],
          ),
        ),
      ],
    );
  }
}
