import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';

import '../common/labels.dart';

/// Checks the mapping before copying translations into the answer field.
class OrderedTranslationDialog extends StatefulWidget {
  const OrderedTranslationDialog({super.key, required this.items, required this.initialText});

  final List<ExchangeItem> items;
  final String initialText;

  @override
  State<OrderedTranslationDialog> createState() => _OrderedTranslationDialogState();
}

class _OrderedTranslationDialogState extends State<OrderedTranslationDialog> {
  late final _text = TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lines = orderedTranslationLines(_text.text);
    final items = widget.items;
    final complete = items.isNotEmpty && lines.length == items.length;
    return AlertDialog(
      title: Text(l.chatPasteOrdered),
      scrollable: true,
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.chatOrderedHelp),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('exchange-ordered-text'),
              controller: _text,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(labelText: l.chatTranslationField, border: const OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Text(
              l.chatOrderedCount(lines.length, items.length),
              style: complete ? null : TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            if (lines.isNotEmpty) ...[
              const Divider(),
              SizedBox(
                height: math.min(MediaQuery.sizeOf(context).height * 0.28, 260),
                child: ListView.builder(
                  primary: false,
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${item.label} ${item.text}'),
                      subtitle: Text(index < lines.length ? lines[index] : l.chatOrderedMissing),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('exchange-ordered-insert'),
          onPressed: !complete
              ? null
              : () => Navigator.pop(context, {for (final (index, item) in items.indexed) item.label: lines[index]}),
          child: Text(l.chatOrderedInsert),
        ),
      ],
    );
  }
}
