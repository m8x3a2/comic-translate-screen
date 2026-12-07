/// Parts of the Screen Translator's settings (2026-11-26): a preview of the
/// translation as the screen will show it (the same drawing as the
/// overlays), colour swatches for the plate and its text, and the global
/// keys with a dialog that waits for a combination.
library;

import 'package:ct_core/ct_core.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../screen/overlay_painter.dart';
import '../../screen/screen_keys.dart';
import '../../screen/screen_mode.dart';
import '../../screen/translation_window.dart';
import '../../state/app_state.dart';
import '../common/key_bindings.dart';
import '../common/labels.dart';
import 'keys_section.dart' show KeyCap;

/// The translation of [ScreenToolSettings] as it will look over a game's
/// dialogue line (or in its window).
class ScreenPlatePreview extends StatelessWidget {
  const ScreenPlatePreview({super.key, required this.settings, required this.original, required this.translation});

  final ScreenToolSettings settings;

  /// The text "on the screen" and its translation (in capitals, so that the
  /// letter case setting shows).
  final String original;
  final String translation;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      height: 150,
      child: CustomPaint(painter: _PreviewPainter(settings, original, translation), child: const SizedBox.expand()),
    ),
  );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.settings, this.original, this.translation);

  final ScreenToolSettings settings;
  final String original;
  final String translation;

  static const _paper = Color(0xFFF4EBDD);
  static const _ink = Color(0xFF2B2B2B);

  @override
  void paint(Canvas canvas, Size size) {
    // A game: a scene and a dialogue box with the line.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4A6FA5), Color(0xFF1F2F45)],
        ).createShader(Offset.zero & size),
    );
    final window = settings.display == ScreenDisplay.window;
    final boxWidth = window ? size.width * 0.48 : size.width - 32;
    final box = Rect.fromLTWH(16, size.height - 82, boxWidth, 66);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = _paper);
    final line = TextPainter(
      text: TextSpan(
        text: original,
        style: const TextStyle(color: _ink, fontSize: 17, height: 1.2),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 2,
    )..layout(maxWidth: box.width - 24);
    final textAt = Offset(box.left + 12, box.top + (box.height - line.height) / 2);
    line.paint(canvas, textAt);
    final style = PlateStyle.of(settings);
    if (window) {
      // Where the text is read from, and the window beside it.
      canvas.drawRect(
        box.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF4FC3F7),
      );
      final w = Rect.fromLTWH(box.right + 16, 12, size.width - box.right - 28, size.height - 24);
      canvas.save();
      canvas.translate(w.left, w.top);
      drawTranslationWindow(
        canvas,
        w.size,
        1,
        translation: screenTextCase(translation, settings.textCase),
        original: settings.windowOriginal ? original : '',
        style: style,
      );
      canvas.restore();
      return;
    }
    // The plate over the line, laid out as on the screen.
    final rows = (line.height / (17 * 1.2)).round().clamp(1, 2);
    final block =
        TextBlock(
            xyxy: BBox(
              textAt.dx.floor(),
              textAt.dy.floor(),
              (textAt.dx + line.width).ceil(),
              (textAt.dy + line.height).ceil(),
            ),
            translation: translation,
          )
          ..lines = [
            for (var i = 0; i < rows; i++)
              TextLine.box(
                BBox(
                  textAt.dx.floor(),
                  (textAt.dy + i * line.height / rows).floor(),
                  (textAt.dx + line.width).ceil(),
                  (textAt.dy + (i + 1) * line.height / rows).ceil(),
                ),
              ),
          ];
    final plates = layoutPlates(
      [block],
      size.width.floor(),
      size.height.floor(),
      measureWithSystemFont,
      style: style,
      lineWidth: widthWithSystemFont,
    );
    drawPlates(canvas, plates, style, paperAt: (_) => (_paper, inkOn(_paper)));
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.settings.lookKey != settings.lookKey || old.original != original || old.translation != translation;
}

/// Colours offered for plates and for their text.
const plateSwatches = [
  0xFF202020,
  0xFF000000,
  0xFF37474F,
  0xFF1A237E,
  0xFF1B5E20,
  0xFF7F0000,
  0xFF4A148C,
  0xFFF7F7F2,
  0xFFFFF59D,
  0xFFBBDEFB,
  0xFFFFCC80,
  0xFFF8BBD0,
];

const textSwatches = [
  0xFFFFFFFF,
  0xFF111111,
  0xFFFFEB3B,
  0xFFFFF59D,
  0xFF80DEEA,
  0xFFC6FF00,
  0xFFFFB74D,
  0xFFFF5252,
  0xFF2962FF,
  0xFFBDBDBD,
];

/// Presets and a custom colour picker for a plate or its text.
class ColourSwatches extends StatelessWidget {
  const ColourSwatches({
    super.key,
    required this.label,
    required this.colours,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<int> colours;
  final int value;
  final ValueChanged<int> onChanged;

  Future<void> _pick(BuildContext context) async {
    final colour = await showDialog<int>(
      context: context,
      builder: (_) => _ColourPicker(title: label, initialColour: value),
    );
    if (colour != null && colour != value && context.mounted) onChanged(colour);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final c in colours)
                Tooltip(
                  message: _colourHex(c),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => onChanged(c),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: (c & 0xFFFFFF) == (value & 0xFFFFFF)
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                          width: (c & 0xFFFFFF) == (value & 0xFFFFFF) ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => _pick(context),
                icon: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Color(value),
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                ),
                label: Text(context.l10n.screenChooseColour),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _colourHex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

int? _parseColour(String text) {
  if (!RegExp(r'^#?[a-fA-F0-9]{6}$').hasMatch(text)) return null;
  return 0xFF000000 | int.parse(text.substring(text.length - 6), radix: 16);
}

class _ColourPicker extends StatefulWidget {
  const _ColourPicker({required this.title, required this.initialColour});

  final String title;
  final int initialColour;

  @override
  State<_ColourPicker> createState() => _ColourPickerState();
}

class _ColourPickerState extends State<_ColourPicker> {
  final _form = GlobalKey<FormState>();
  late final _hex = TextEditingController(text: _colourHex(widget.initialColour));
  late var _colour = HSVColor.fromColor(Color(widget.initialColour));

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _update(HSVColor colour) {
    setState(() => _colour = colour);
    _hex.text = _colourHex(colour.toColor().toARGB32());
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final hue = HSVColor.fromAHSV(1, _colour.hue, 1, 1).toColor();
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: 280,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Builder(
                  builder: (palette) {
                    void pick(Offset at) {
                      final size = palette.size!;
                      _update(
                        _colour
                            .withSaturation((at.dx / size.width).clamp(0.0, 1.0))
                            .withValue((1 - at.dy / size.height).clamp(0.0, 1.0)),
                      );
                    }

                    return GestureDetector(
                      key: const ValueKey('screen-colour-palette'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (event) => pick(event.localPosition),
                      onPanStart: (event) => pick(event.localPosition),
                      onPanUpdate: (event) => pick(event.localPosition),
                      child: CustomPaint(painter: _PalettePainter(_colour, hue)),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Align(alignment: Alignment.centerLeft, child: Text(l.screenColourHue)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const SizedBox(
                      width: double.infinity,
                      height: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.circular(5)),
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFFFF0000),
                              Color(0xFFFFFF00),
                              Color(0xFF00FF00),
                              Color(0xFF00FFFF),
                              Color(0xFF0000FF),
                              Color(0xFFFF00FF),
                              Color(0xFFFF0000),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Slider(
                      padding: EdgeInsets.zero,
                      value: _colour.hue,
                      max: 360,
                      thumbColor: hue,
                      activeColor: Colors.transparent,
                      inactiveColor: Colors.transparent,
                      semanticFormatterCallback: (value) => '${l.screenColourHue}: ${value.round()}°',
                      onChanged: (value) => _update(_colour.withHue(value)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _colour.toColor(),
                      border: Border.all(color: Theme.of(context).colorScheme.outline),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _hex,
                      decoration: const InputDecoration(labelText: 'HEX', hintText: '#RRGGBB'),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
                        LengthLimitingTextInputFormatter(7),
                      ],
                      validator: (text) => _parseColour(text ?? '') == null ? l.screenColourInvalid : null,
                      onChanged: (text) {
                        final value = _parseColour(text);
                        if (value != null) setState(() => _colour = HSVColor.fromColor(Color(value)));
                      },
                    ),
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
          onPressed: () {
            if (_form.currentState!.validate()) Navigator.pop(context, _parseColour(_hex.text));
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}

class _PalettePainter extends CustomPainter {
  const _PalettePainter(this.colour, this.hue);

  final HSVColor colour;
  final Color hue;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final saturation = LinearGradient(colors: [Colors.white, hue]);
    const value = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Colors.transparent, Colors.black],
    );
    canvas.drawRect(bounds, Paint()..shader = saturation.createShader(bounds));
    canvas.drawRect(bounds, Paint()..shader = value.createShader(bounds));
    final point = Offset(size.width * colour.saturation, size.height * (1 - colour.value));
    final outline = Paint()..style = PaintingStyle.stroke;
    canvas.drawCircle(point, 7, outline..strokeWidth = 4);
    canvas.drawCircle(
      point,
      7,
      outline
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_PalettePainter oldDelegate) => oldDelegate.colour != colour;
}

/// The name of a key action as the settings show it.
String screenKeyLabel(AppLocalizations l, ScreenKeyAction a) => switch (a) {
  ScreenKeyAction.once => l.screenArea,
  ScreenKeyAction.watch => l.screenWatch,
  ScreenKeyAction.again => l.screenAgain,
  ScreenKeyAction.clear => l.screenClear,
  ScreenKeyAction.multi => l.screenMulti,
  ScreenKeyAction.whole => l.screenWhole,
  ScreenKeyAction.original => l.screenOriginal,
};

/// The global keys of the Screen Translator: each action with its key, a
/// button to change it and one to put the default back; keys another
/// program has are marked.
class ScreenKeysEditor extends ConsumerWidget {
  const ScreenKeysEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final tool = ref.watch(settingsProvider.select((s) => s.screenTool));
    final refused = ref.watch(screenKeysRefusedProvider);
    void change(ScreenToolSettings Function(ScreenToolSettings t) f) =>
        ref.read(settingsProvider.notifier).change((s) => s.screenTool = f(s.screenTool));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in ScreenKeyAction.values)
          ListTile(
            dense: true,
            enabled: tool.hotKeys,
            contentPadding: const EdgeInsets.only(left: 4),
            title: Text(screenKeyLabel(l, a)),
            subtitle: tool.hotKeys && refused.contains(a)
                ? Text(l.screenKeyRefused, style: TextStyle(color: theme.colorScheme.error))
                : null,
            onTap: () async {
              final chosen = await showDialog<({KeyCombo? combo})>(
                context: context,
                builder: (_) => _ScreenKeyDialog(label: screenKeyLabel(l, a)),
              );
              if (chosen != null) change((t) => withScreenKey(t, a, chosen.combo));
            },
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tool.keyOf(a).isEmpty)
                  Text(l.keysNone, style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic))
                else
                  KeyCap(tool.keyOf(a)),
                SizedBox(
                  width: 40,
                  child: tool.keys.containsKey(a.id)
                      ? IconButton(
                          tooltip: l.keysDefault,
                          onPressed: tool.hotKeys
                              ? () => change((t) => t.copyWith(keys: {...t.keys}..remove(a.id)))
                              : null,
                          icon: const Icon(Icons.restart_alt, size: 20),
                        )
                      : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Waits for a combination for a global key: returns it, `(combo: null)`
/// for "no key", or null when cancelled.
class _ScreenKeyDialog extends StatefulWidget {
  const _ScreenKeyDialog({required this.label});

  final String label;

  @override
  State<_ScreenKeyDialog> createState() => _ScreenKeyDialogState();
}

class _ScreenKeyDialogState extends State<_ScreenKeyDialog> {
  KeyCombo? _combo;

  @override
  void initState() {
    super.initState();
    capturingShortcut = true;
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    capturingShortcut = false;
    super.dispose();
  }

  bool _onKey(KeyEvent e) {
    if (e is KeyDownEvent) {
      final combo = KeyCombo.ofEvent(e, HardwareKeyboard.instance);
      if (combo != null && mounted) setState(() => _combo = combo);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final combo = _combo;
    final problem = combo == null ? null : screenKeyProblem(combo);
    return AlertDialog(
      icon: const Icon(Icons.keyboard_outlined),
      title: Text(l.keysCaptureTitle(widget.label)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.screenKeyCaptureBody),
            const SizedBox(height: 16),
            KeyCap(combo?.toString() ?? '…', large: true),
            const SizedBox(height: 12),
            if (problem != null)
              Text(
                switch (problem) {
                  ScreenKeyProblem.needsModifier => l.screenKeyNeedsModifier,
                  ScreenKeyProblem.reserved => l.screenKeyReserved,
                  ScreenKeyProblem.unknown => l.screenKeyUnknown,
                },
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        TextButton(onPressed: () => Navigator.pop(context, (combo: null)), child: Text(l.keysCaptureNoKey)),
        FilledButton(
          onPressed: combo == null || problem != null ? null : () => Navigator.pop(context, (combo: combo)),
          child: Text(l.save),
        ),
      ],
    );
  }
}
