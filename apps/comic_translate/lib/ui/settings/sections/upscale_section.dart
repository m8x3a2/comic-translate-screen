/// Settings → Upscaling.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/app_state.dart';
import '../../common/labels.dart';
import '../settings_controls.dart';

class UpscaleSection extends ConsumerWidget {
  const UpscaleSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final u = ref.watch(settingsProvider.select((s) => s.upscale));
    void set(UpscaleSettings Function(UpscaleSettings u) f) => changeSettings(ref, (s) => s.upscale = f(s.upscale));
    return SettingsGroup(
      children: [
        Text(l.upscaleHelp, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),
        SettingsDropdown(
          label: l.upscaleMode,
          value: u.mode,
          options: {
            UpscaleMode.auto: l.upscaleAuto,
            UpscaleMode.off: l.upscaleOff,
            UpscaleMode.x2: '×2',
            UpscaleMode.x3: '×3',
            UpscaleMode.x4: '×4',
            UpscaleMode.width: l.upscaleWidth,
          },
          onChanged: (v) => set((u) => u.copyWith(mode: v)),
        ),
        if (u.mode == UpscaleMode.width)
          settingsNumber(
            'upscale_width',
            l.upscaleWidthValue,
            u.targetWidth,
            (v) => set((u) => u.copyWith(targetWidth: v.toInt().clamp(256, 8192))),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: 'fast',
            decoration: InputDecoration(labelText: l.upscaleMethod),
            items: [
              DropdownMenuItem(value: 'fast', child: Text(l.upscaleFast)),
              DropdownMenuItem(value: 'good', enabled: false, child: Text(l.upscaleGood)),
              DropdownMenuItem(value: 'best', enabled: false, child: Text(l.upscaleBest)),
            ],
            onChanged: (_) {},
          ),
        ),
      ],
    );
  }
}
