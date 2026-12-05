/// Text fields of a dialog that live as long as the dialog itself.
///
/// A dialog is still drawn while it closes, after `showDialog` has already
/// returned: controllers disposed right after it are used disposed. Here
/// they belong to the dialog's own state and go with it.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Builds a dialog over controllers made from [initial] (one each), kept
/// until the dialog is gone; `setState` draws it again.
class OwnedFields extends StatefulWidget {
  const OwnedFields({super.key, required this.initial, required this.builder});

  final List<String> initial;
  final Widget Function(BuildContext context, List<TextEditingController> fields, StateSetter setState) builder;

  @override
  State<OwnedFields> createState() => _OwnedFieldsState();
}

class _OwnedFieldsState extends State<OwnedFields> {
  late final _fields = [for (final t in widget.initial) TextEditingController(text: t)];

  @override
  void dispose() {
    for (final f in _fields) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _fields, setState);
}

/// One line asked in a dialog ([initial] offered): the text trimmed, null
/// when cancelled or empty. [problem]: what is wrong with the text as it is
/// typed (shown under the field, "Save" off), null when it is fine. [above]:
/// a line over the field; [aboveColour] its colour.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
  String? label,
  String? help,
  String? above,
  Color? aboveColour,
  TextInputType? keyboardType,
  String? Function(String text)? problem,
  String? save,
}) {
  final l = AppLocalizations.of(context);
  return showDialog<String>(
    context: context,
    builder: (c) => OwnedFields(
      initial: [initial],
      builder: (c, f, setState) {
        final text = f.single.text.trim();
        final wrong = text.isEmpty ? null : problem?.call(text);
        final ok = text.isNotEmpty && wrong == null;
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (above != null) ...[
                  Text(above, style: Theme.of(c).textTheme.bodySmall?.copyWith(color: aboveColour)),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: f.single,
                  autofocus: true,
                  keyboardType: keyboardType,
                  decoration: InputDecoration(
                    labelText: label,
                    helperText: help == null || help.isEmpty ? null : help,
                    helperMaxLines: 3,
                    errorText: wrong,
                    errorMaxLines: 4,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (ok) Navigator.pop(c, text);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
            FilledButton(onPressed: ok ? () => Navigator.pop(c, text) : null, child: Text(save ?? l.webChatRecordSave)),
          ],
        );
      },
    ),
  );
}
