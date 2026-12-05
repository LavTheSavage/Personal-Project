import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../services/notification_service.dart';
import '../state/task_controller.dart';
import '../theme.dart';
import 'reliability_page.dart';
import 'task_sheet.dart';
import 'task_tile.dart';

enum TaskFilter { today, upcoming, all }

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});
  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> with WidgetsBindingObserver {
  TaskFilter _filter = TaskFilter.today;
  bool _needsSetup = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkSetup();
    _startTick();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(taskControllerProvider.notifier).syncNow());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  // Done/Snooze taps happen in a background isolate, so reload on return.
  // Redraws once a minute while the app is on screen (snooze countdowns, overdue
  // grouping). It stops when the app leaves the foreground, so it costs nothing idle.
  void _startTick() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      final c = ref.read(taskControllerProvider.notifier);
      c.refresh();
      c.syncNow();
      _checkSetup();
      _startTick();
    } else if (s == AppLifecycleState.paused) {
      _tick?.cancel();
    }
  }

  Future<void> _checkSetup() async {
    final s = await NotificationService.instance.status();
    if (mounted) setState(() => _needsSetup = !s.allGood);
  }

  Future<void> _openSetup() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ReliabilityPage()));
    _checkSetup();
  }

  Future<void> _edit(Task t) async {
    final deleted = await showTaskSheet(context, task: t);
    if (deleted == true) _delete(t);
  }

  void _delete(Task t) {
    final c = ref.read(taskControllerProvider.notifier);
    c.remove(t);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: const Text('Task deleted'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(label: 'Undo', onPressed: () => c.restore(t)),
      ));
  }

  void _toggle(Task t) {
    HapticFeedback.lightImpact();
    ref.read(taskControllerProvider.notifier).toggle(t);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tasks = ref.watch(taskControllerProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTaskSheet(context),
        backgroundColor: p.content,
        foregroundColor: p.bg,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New task', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: SafeArea(
        child: tasks.when(
          data: (list) => _body(list, p),
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const Center(child: Text('Couldn’t load your tasks.')),
        ),
      ),
    );
  }

  Widget _body(List<Task> all, Palette p) {
    final now = DateTime.now();
    final endToday = DateTime(now.year, now.month, now.day + 1);

    int byDue(Task a, Task b) {
      if (a.dueAt == null && b.dueAt == null) return a.createdAt.compareTo(b.createdAt);
      if (a.dueAt == null) return 1;
      if (b.dueAt == null) return -1;
      return a.dueAt!.compareTo(b.dueAt!);
    }

    bool inFilter(Task t) {
      final d = t.dueAt;
      switch (_filter) {
        case TaskFilter.today:
          return d != null ? d.isBefore(endToday) : t.priority == TaskPriority.immediate;
        case TaskFilter.upcoming:
          return d != null && !d.isBefore(endToday);
        case TaskFilter.all:
          return true;
      }
    }

    final shown = all.where((t) => !t.done && inFilter(t)).toList()..sort(byDue);
    final overdue =
        shown.where((t) => t.dueAt != null && t.dueAt!.isBefore(now)).toList();
    final rest = shown.where((t) => !overdue.contains(t)).toList();
    final done = _filter == TaskFilter.all
        ? (all.where((t) => t.done).toList()
          ..sort((a, b) => (b.doneAt ?? b.updatedAt).compareTo(a.doneAt ?? a.updatedAt)))
        : <Task>[];

    final rows = <Widget>[];
    void section(String title, List<Task> items,
        {Color? dot, bool showPriority = false}) {
      if (items.isEmpty) return;
      rows.add(_SectionHeader(title: title, dot: dot, count: items.length));
      for (final t in items) {
        rows.add(_row(t, p, showPriority: showPriority));
      }
    }

    section('Overdue', overdue, showPriority: true);
    for (final pr in TaskPriority.values) {
      section(pr.label, rest.where((t) => t.priority == pr).toList(),
          dot: p.forPriority(pr));
    }
    section('Completed', done.take(20).toList());

    final (title, empty, emptyHint) = switch (_filter) {
      TaskFilter.today => ('Today', 'Nothing due today', 'Enjoy it, or add what’s next.'),
      TaskFilter.upcoming => ('Upcoming', 'Nothing coming up', 'Tasks with a later date appear here.'),
      TaskFilter.all => ('All tasks', 'No tasks yet', 'Add the first thing you keep forgetting.'),
    };

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 12, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -0.8)),
                      const SizedBox(height: 2),
                      Text(DateFormat('EEEE, d MMMM').format(now),
                          style: TextStyle(fontSize: 15, color: p.secondary)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Reminder settings',
                  onPressed: _openSetup,
                  icon: Icon(Icons.tune_rounded, color: p.content),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: CupertinoSlidingSegmentedControl<TaskFilter>(
              groupValue: _filter,
              backgroundColor: p.fill,
              thumbColor: p.card,
              onValueChanged: (v) => setState(() => _filter = v ?? _filter),
              children: {
                for (final f in TaskFilter.values)
                  f: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      switch (f) {
                        TaskFilter.today => 'Today',
                        TaskFilter.upcoming => 'Upcoming',
                        TaskFilter.all => 'All',
                      },
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600, color: p.content),
                    ),
                  ),
              },
            ),
          ),
        ),
        if (_needsSetup)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Material(
                color: p.fill,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _openSetup,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text('Reminders may arrive late. Review settings.',
                              style: TextStyle(fontSize: 15)),
                        ),
                        Icon(Icons.chevron_right_rounded, color: p.secondary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (rows.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 96),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(empty,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(emptyHint,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: p.secondary)),
                  ],
                ),
              ),
            ),
          )
        else
          SliverList(delegate: SliverChildListDelegate(rows)),
        const SliverToBoxAdapter(child: SizedBox(height: 104)),
      ],
    );
  }

  void _complete(Task t) {
    HapticFeedback.mediumImpact();
    final c = ref.read(taskControllerProvider.notifier);
    c.toggle(t);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(t.done ? 'Marked not done' : 'Marked done'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(label: 'Undo', onPressed: () => c.save(t)),
      ));
  }

  Widget _swipeBg(Palette p, Alignment a, IconData icon, String label) => Container(
        color: p.fill,
        alignment: a,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Icon(icon, color: p.content, semanticLabel: label),
      );

  // Swipe right completes (the row springs back), swipe left deletes.
  Widget _row(Task t, Palette p, {bool showPriority = false}) => Dismissible(
        key: ValueKey(t.id),
        confirmDismiss: (dir) async {
          if (dir == DismissDirection.startToEnd) {
            _complete(t);
            return false;
          }
          return true;
        },
        onUpdate: (d) {
          if (d.reached && !d.previousReached) HapticFeedback.selectionClick();
        },
        onDismissed: (_) => _delete(t),
        background: _swipeBg(p, Alignment.centerLeft,
            t.done ? Icons.undo_rounded : Icons.check_rounded,
            t.done ? 'Mark not done' : 'Mark done'),
        secondaryBackground:
            _swipeBg(p, Alignment.centerRight, Icons.delete_outline_rounded, 'Delete'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TaskTile(
              task: t,
              showPriority: showPriority,
              onTap: () => _edit(t),
              onToggle: () => _toggle(t),
            ),
            Divider(height: 1, indent: 64, endIndent: 24, color: p.hairline),
          ],
        ),
      );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count, this.dot});
  final String title;
  final int count;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
      child: Row(
        children: [
          if (dot != null) ...[
            Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            const SizedBox(width: 8),
          ],
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Text('$count', style: TextStyle(fontSize: 15, color: p.secondary)),
        ],
      ),
    );
  }
}
