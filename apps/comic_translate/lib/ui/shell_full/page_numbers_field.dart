/// "Pages: 1,5-8,10" (the owner's idea): picks pages by their numbers for
/// the steps, the chat, the export and "Translate selected". While it is not
/// being typed in, it shows the pages picked now.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/workspace.dart';
import '../common/labels.dart';

class PageNumbersField extends ConsumerWidget {
  const PageNumbersField({super.key, this.enabled = true, this.dense = true});

  final bool enabled;

  /// Narrow: the label goes inside the field as a hint.
  final bool dense;

  /// The picked pages as numbers.
  static String _numbers(WorkspaceState ws) {
    final ids = ws.pickedPageIds;
    return pageNumbersText([
      for (final (i, page) in ws.pages.indexed)
        if (ids.contains(page.id)) i,
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final count = ref.watch(workspaceProvider.select((s) => s.pages.length));
    return NumbersField(
      key: const ValueKey('page-numbers'),
      now: ref.watch(workspaceProvider.select(_numbers)),
      count: count,
      enabled: enabled && count > 1,
      label: dense ? null : l.pageNumbers,
      hint: l.pageNumbersHint,
      tip: l.pageNumbersTip,
      wrong: (part) => l.pageNumbersWrong(part, '$count'),
      onPick: ref.read(workspaceProvider.notifier).pickPages,
    );
  }
}

/// Bubbles of the current page picked by their numbers, `1,5-8` (the
/// owner's wish, 2026-12-09).
class BlockNumbersField extends ConsumerWidget {
  const BlockNumbersField({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final count = ref.watch(workspaceProvider.select((s) => s.currentPage?.blocks.length ?? 0));
    final now = ref.watch(workspaceProvider.select((s) => pageNumbersText(s.blockSelection.toList()..sort())));
    return NumbersField(
      key: const ValueKey('block-numbers'),
      now: now,
      count: count,
      enabled: enabled && count > 1,
      hint: l.pageNumbersHint,
      tip: l.blockNumbersTip,
      wrong: (part) => l.blockNumbersWrong(part, '$count'),
      onPick: (picked) {
        final ws = ref.read(workspaceProvider.notifier);
        ws.selectBlock(null);
        ws.pickBlocks(picked.toList()..sort());
      },
    );
  }
}

/// Numbers typed, `1,5-8,10`, picked with Enter; while not being typed in,
/// it shows [now], what is picked.
class NumbersField extends StatefulWidget {
  const NumbersField({
    super.key,
    required this.now,
    required this.count,
    required this.hint,
    required this.tip,
    required this.wrong,
    required this.onPick,
    this.label,
    this.enabled = true,
  });

  final String now;
  final int count;
  final String? label;
  final String hint;
  final String tip;

  /// The message for a part that is not a number of 1..[count].
  final String Function(String part) wrong;

  /// The 0-based indexes picked.
  final void Function(Set<int> picked) onPick;
  final bool enabled;

  @override
  State<NumbersField> createState() => _NumbersFieldState();
}

class _NumbersFieldState extends State<NumbersField> {
  late final _text = TextEditingController(text: widget.now);
  final _focus = FocusNode();

  /// The part that is not a number, after Enter.
  String? _wrong;

  @override
  void initState() {
    super.initState();
    _focus.addListener(
      () => setState(() {
        if (_focus.hasFocus) return;
        _wrong = null;
        _text.text = widget.now;
      }),
    );
  }

  @override
  void didUpdateWidget(NumbersField old) {
    super.didUpdateWidget(old);
    // Shows what is picked unless the user is typing.
    if (old.now != widget.now && !_focus.hasFocus) _text.text = widget.now;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _pick() {
    try {
      final picked = parsePageNumbers(_text.text, widget.count);
      if (picked.isEmpty) return;
      widget.onPick(picked);
      setState(() => _wrong = null);
      _focus.unfocus();
    } on FormatException catch (e) {
      setState(() => _wrong = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Tooltip(
      message: widget.tip,
      waitDuration: const Duration(milliseconds: 600),
      child: TextField(
        controller: _text,
        focusNode: _focus,
        enabled: widget.enabled,
        style: Theme.of(context).textTheme.bodySmall,
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.checklist, size: 18),
          prefixIconConstraints: const BoxConstraints(minWidth: 32),
          labelText: widget.label,
          hintText: widget.hint,
          errorText: _wrong == null ? null : widget.wrong(_wrong!),
          errorMaxLines: 3,
          suffixIcon: _focus.hasFocus
              ? IconButton(
                  tooltip: l.pageNumbersPick,
                  visualDensity: VisualDensity.compact,
                  onPressed: _pick,
                  icon: const Icon(Icons.keyboard_return, size: 18),
                )
              : null,
        ),
        onSubmitted: (_) => _pick(),
      ),
    );
  }
}
