import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme.dart';
import '../util/format.dart';

class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.onTap,
    required this.onToggle,
    this.showPriority = false,
  });

  final Task task;
  final VoidCallback onTap, onToggle;
  final bool showPriority; // true where the section doesn't already name it

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final t = task;
    final color = p.forPriority(t.priority);
    final meta = [
      if (showPriority) t.priority.label,
      t.category,
      if (t.dueAt != null) dueLabel(t.dueAt!),
    ].join(' · ');

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 24, 4),
          child: Row(
            children: [
              _Ring(
                color: color,
                bg: p.bg,
                done: t.done,
                strong: t.priority == TaskPriority.immediate,
                onTap: onToggle,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: t.done ? p.secondary : p.content,
                        decoration: t.done ? TextDecoration.lineThrough : null,
                        decorationColor: p.secondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(meta,
                              style:
                                  TextStyle(fontSize: 14, color: p.secondary)),
                        ),
                        if (t.repeat != Repeat.none) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.repeat_rounded,
                              size: 14,
                              color: p.secondary,
                              semanticLabel: t.repeat == Repeat.daily
                                  ? 'Repeats daily'
                                  : 'Repeats weekly'),
                        ],
                      ],
                    ),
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

/// The completion ring doubles as the priority marker: colour carries the
/// priority, and Immediate also gets a heavier stroke so it never relies on
/// colour alone.
class _Ring extends StatelessWidget {
  const _Ring({
    required this.color,
    required this.bg,
    required this.done,
    required this.strong,
    required this.onTap,
  });

  final Color color, bg;
  final bool done, strong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      label: done ? 'Mark as not done' : 'Mark as done',
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration:
                  reduce ? Duration.zero : const Duration(milliseconds: 160),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? color : Colors.transparent,
                border: Border.all(color: color, width: strong ? 2.75 : 1.75),
              ),
              child:
                  done ? Icon(Icons.check_rounded, size: 16, color: bg) : null,
            ),
          ),
        ),
      ),
    );
  }
}
