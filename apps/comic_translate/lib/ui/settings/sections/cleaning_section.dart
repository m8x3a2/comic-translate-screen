/// Settings → Cleaning.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/app_state.dart';
import '../../common/labels.dart';
import '../settings_controls.dart';

class CleaningSection extends ConsumerWidget {
  const CleaningSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = ref.watch(settingsProvider);
    final inpaint = s.inpaint;
    InpaintConfig withInpaint({HdStrategy? strategy, int? resizeLimit, int? cropMargin, int? cropTriggerSize}) =>
        InpaintConfig(
          strategy: strategy ?? inpaint.strategy,
          resizeLimit: resizeLimit ?? inpaint.resizeLimit,
          cropMargin: cropMargin ?? inpaint.cropMargin,
          cropTriggerSize: cropTriggerSize ?? inpaint.cropTriggerSize,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l.inpainter,
          children: [
            SettingsDropdown<CleanLevel?>(
              label: l.cleanLevel,
              value: CleanLevel.of(s),
              options: {
                CleanLevel.simple: l.cleanLevelSimple,
                CleanLevel.medium: l.cleanLevelMedium,
                CleanLevel.high: l.cleanLevelHigh,
                if (CleanLevel.of(s) == null) null: l.cleanLevelCustom,
              },
              onChanged: (v) {
                if (v != null) changeSettings(ref, v.applyTo);
              },
              info: l.cleanLevelInfo,
            ),
            if (s.textMask.isNotEmpty)
              settingsSwitch(
                l.colourLetters,
                s.colourLetters,
                (v) => changeSettings(ref, (s) => s.colourLetters = v),
                info: l.colourLettersInfo,
              ),
          ],
        ),
        SettingsGroup(
          title: l.hdStrategy,
          children: [
            SettingsDropdown(
              label: l.hdStrategyField,
              info: l.hdStrategyInfo,
              value: inpaint.strategy,
              options: {HdStrategy.resize: l.hdResize, HdStrategy.crop: l.hdCrop, HdStrategy.original: l.hdOriginal},
              onChanged: (v) => changeSettings(ref, (s) => s.inpaint = withInpaint(strategy: v)),
            ),
            if (inpaint.strategy == HdStrategy.resize)
              settingsNumber(
                'resize_limit',
                l.resizeLimit,
                inpaint.resizeLimit,
                (v) => changeSettings(ref, (s) => s.inpaint = withInpaint(resizeLimit: v.toInt().clamp(256, 8192))),
                info: l.resizeLimitInfo,
              ),
            if (inpaint.strategy == HdStrategy.crop) ...[
              settingsNumber(
                'crop_margin',
                l.cropMargin,
                inpaint.cropMargin,
                (v) => changeSettings(ref, (s) => s.inpaint = withInpaint(cropMargin: v.toInt().clamp(0, 4096))),
                info: l.cropMarginInfo,
              ),
              settingsNumber(
                'crop_trigger',
                l.cropTrigger,
                inpaint.cropTriggerSize,
                (v) => changeSettings(ref, (s) => s.inpaint = withInpaint(cropTriggerSize: v.toInt().clamp(64, 8192))),
                info: l.cropTriggerInfo,
              ),
            ],
          ],
        ),
      ],
    );
  }
}
