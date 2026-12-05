import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/task.dart';
import '../state/task_controller.dart';
import '../theme.dart';
import '../util/format.dart';

/// Returns true when the person asked to delete the task.
Future<bool?> showTaskSheet(BuildContext context, {Task? task}) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TaskSheet(task: task),
    );

class TaskSheet extends ConsumerStatefulWidget {
  const TaskSheet({super.key, this.task});
  final Task? task;
  @override
  ConsumerState<TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends ConsumerState<TaskSheet> {
  late final TextEditingController _title;
  late final TextEditingController _notes;
  late TaskPriority _priority;
  late String _category;
  DateTime? _due;
  late int _remind;
  late Repeat _repeat;
  bool _remindTouched = false;

  bool get _isNew => widget.task == null;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    _title = TextEditingController(text: t?.title);
    _notes = TextEditingController(text: t?.notes);
    _priority = t?.priority ?? TaskPriority.medium;
    _category = t?.category ?? 'Chores';
    _due = t?.dueAt;
    _remind = t?.remindBefore ?? 0;
    _repeat = t?.repeat ?? Repeat.none;
    _remindTouched = !_isNew;
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  DateTime get _tonight {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day, 20);
  }

  DateTime get _tomorrow {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 1, 9);
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final base = _due ?? DateTime(now.year, now.month, now.day, now.hour + 1);
    final d = await showDatePicker(
      context: context,
      initialDate: base.isBefore(now) ? now : base,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (t == null || !mounted) return;
    setState(() => _due = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  void _setCategory(String c) => setState(() {
        _category = c;
        // Assignments are usually too late if reminded at the deadline.
        if (!_remindTouched) _remind = c == 'Assignment' ? 1440 : 0;
      });

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final ctrl = ref.read(taskControllerProvider.notifier);
    final hasDue = _due != null;
    final t = widget.task == null
        ? Task.create(
            title: title,
            notes: _notes.text.trim(),
            priority: _priority,
            category: _category,
            dueAt: _due,
            remindBefore: hasDue ? _remind : 0,
            repeat: hasDue ? _repeat : Repeat.none,
          )
        : widget.task!.copyWith(
            title: title,
            notes: _notes.text.trim(),
            priority: _priority,
            category: _category,
            dueAt: _due,
            clearDue: !hasDue,
            remindBefore: hasDue ? _remind : 0,
            repeat: hasDue ? _repeat : Repeat.none,
          );
    Navigator.of(context).pop();
    await ctrl.save(t);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final canSave = _title.text.trim().isNotEmpty;
    final tonightOk = DateTime.now().hour < 19;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: p.content),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  Expanded(
                    child: Text(_isNew ? 'New task' : 'Task',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: p.content),
                    onPressed: canSave ? _save : null,
                    child: Text(_isNew ? 'Add' : 'Save',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _title,
                      autofocus: _isNew,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'What do you need to do?',
                        hintStyle: TextStyle(color: p.secondary),
                        border: InputBorder.none,
                      ),
                    ),
                    TextField(
                      controller: _notes,
                      minLines: 1,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(fontSize: 16),
                      decoration: InputDecoration(
                        hintText: 'Notes',
                        hintStyle: TextStyle(color: p.secondary),
                        border: InputBorder.none,
                      ),
                    ),
                    if (widget.task?.isSnoozed == true)
                      Row(
                        children: [
                          Icon(Icons.snooze_rounded, size: 18, color: p.secondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Snoozed until ${TimeOfDay.fromDateTime(widget.task!.snoozedUntil!).format(context)}',
                              style: TextStyle(fontSize: 15, color: p.secondary),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(foregroundColor: p.content),
                            onPressed: () {
                              ref.read(taskControllerProvider.notifier).cancelSnooze(widget.task!);
                              Navigator.of(context).pop();
                            },
                            child: const Text('Cancel snooze'),
                          ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    _Label('Priority', p),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final pr in TaskPriority.values)
                        _Pill(
                          label: pr.label,
                          dot: p.forPriority(pr),
                          selected: _priority == pr,
                          onTap: () => setState(() => _priority = pr),
                        ),
                    ]),
                    const SizedBox(height: 20),
                    _Label('Category', p),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final c in categories)
                        _Pill(label: c, selected: _category == c, onTap: () => _setCategory(c)),
                    ]),
                    const SizedBox(height: 20),
                    _Label('Due', p),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (tonightOk)
                        _Pill(
                          label: 'Tonight',
                          selected: _due == _tonight,
                          onTap: () => setState(() => _due = _tonight),
                        ),
                      _Pill(
                        label: 'Tomorrow',
                        selected: _due == _tomorrow,
                        onTap: () => setState(() => _due = _tomorrow),
                      ),
                      _Pill(
                        label: 'Pick date…',
                        selected: _due != null &&
                            _due != _tomorrow &&
                            !(tonightOk && _due == _tonight),
                        onTap: _pickDue,
                      ),
                    ]),
                    if (_due != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(dueLabel(_due!),
                                style: TextStyle(fontSize: 15, color: p.secondary)),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(foregroundColor: p.content),
                            onPressed: () => setState(() => _due = null),
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                      Divider(height: 1, color: p.hairline),
                      _MenuRow<int>(
                        label: 'Remind',
                        current: _remind,
                        options: const {
                          0: 'At due time',
                          15: '15 minutes before',
                          60: '1 hour before',
                          180: '3 hours before',
                          1440: '1 day before',
                        },
                        onSelected: (v) => setState(() {
                          _remind = v;
                          _remindTouched = true;
                        }),
                      ),
                      Divider(height: 1, color: p.hairline),
                      _MenuRow<Repeat>(
                        label: 'Repeat',
                        current: _repeat,
                        options: const {
                          Repeat.none: 'Never',
                          Repeat.daily: 'Every day',
                          Repeat.weekly: 'Every week',
                        },
                        onSelected: (v) => setState(() => _repeat = v),
                      ),
                    ],
                    if (!_isNew) ...[
                      const SizedBox(height: 16),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: p.content),
                        onPressed: () => Navigator.of(context).pop(true),
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Delete task'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.p);
  final String text;
  final Palette p;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.secondary)),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap, this.dot});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.content : p.fill,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dot != null) ...[
                    Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                  ],
                  Text(label,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: selected ? p.bg : p.content)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow<T> extends StatelessWidget {
  const _MenuRow({
    required this.label,
    required this.current,
    required this.options,
    required this.onSelected,
  });
  final String label;
  final T current;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return PopupMenuButton<T>(
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final e in options.entries) PopupMenuItem<T>(value: e.key, child: Text(e.value)),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 16)),
            const Spacer(),
            Text(options[current] ?? '', style: TextStyle(fontSize: 16, color: p.secondary)),
            Icon(Icons.unfold_more_rounded, size: 20, color: p.secondary),
          ],
        ),
      ),
    );
  }
}
