/// "Chats" of the exchange window (the owner's "chat profiles", 2026-12-09):
/// the user adds, changes and deletes the chats, each with how many pictures
/// it takes in one message and whether it takes a ZIP.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../common/labels.dart';

/// The chats as changed, or null when cancelled.
Future<List<ChatProfile>?> showChatProfilesDialog(BuildContext context, List<ChatProfile> profiles) =>
    showDialog<List<ChatProfile>>(context: context, builder: (_) => _ChatProfilesDialog(profiles));

class _Row {
  _Row(ChatProfile p)
    : name = TextEditingController(text: p.name),
      pictures = TextEditingController(text: '${p.pictures}'),
      zip = p.zip;

  final TextEditingController name;
  final TextEditingController pictures;
  bool zip;

  ChatProfile? get profile {
    final n = name.text.trim();
    if (n.isEmpty) return null;
    final count = int.tryParse(pictures.text.trim()) ?? 0;
    return ChatProfile(n, pictures: count.clamp(0, 1000), zip: zip);
  }

  void dispose() {
    name.dispose();
    pictures.dispose();
  }
}

class _ChatProfilesDialog extends StatefulWidget {
  const _ChatProfilesDialog(this.profiles);

  final List<ChatProfile> profiles;

  @override
  State<_ChatProfilesDialog> createState() => _ChatProfilesDialogState();
}

class _ChatProfilesDialogState extends State<_ChatProfilesDialog> {
  late final _rows = [for (final p in widget.profiles) _Row(p)];

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  /// The rows with a name, each name once (the first one stays).
  List<ChatProfile> get _result {
    final seen = <String>{};
    return [
      for (final r in _rows)
        if (r.profile case final p? when seen.add(p.name.toLowerCase())) p,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l.chatProfilesTitle),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.chatProfilesHelp, style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              for (final (i, r) in _rows.indexed)
                Card.outlined(
                  key: ValueKey(r),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 200,
                          child: TextField(
                            key: ValueKey('chat-profile-name-$i'),
                            controller: r.name,
                            decoration: InputDecoration(labelText: l.chatProfileName, isDense: true),
                          ),
                        ),
                        SizedBox(
                          width: 130,
                          child: TextField(
                            key: ValueKey('chat-profile-pictures-$i'),
                            controller: r.pictures,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: InputDecoration(
                              labelText: l.chatMaxPictures,
                              helperText: l.chatProfileNoCheck,
                              isDense: true,
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(value: r.zip, onChanged: (v) => setState(() => r.zip = v ?? false)),
                            Text(l.chatProfileZip),
                          ],
                        ),
                        IconButton(
                          key: ValueKey('chat-profile-delete-$i'),
                          tooltip: l.chatProfileDelete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => setState(() => _rows.removeAt(i).dispose()),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    key: const ValueKey('chat-profile-add'),
                    onPressed: () => setState(() => _rows.add(_Row(const ChatProfile('')))),
                    icon: const Icon(Icons.add),
                    label: Text(l.chatProfileAdd),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      // The ready ones come back; the user's own stay.
                      final have = {for (final r in _rows) r.name.text.trim().toLowerCase()};
                      for (final p in defaultChatProfiles) {
                        if (!have.contains(p.name.toLowerCase())) _rows.add(_Row(p));
                      }
                    }),
                    icon: const Icon(Icons.restore),
                    label: Text(l.chatProfilesReady),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('chat-profiles-save'),
          onPressed: () => Navigator.pop(context, _result),
          child: Text(l.save),
        ),
      ],
    );
  }
}
