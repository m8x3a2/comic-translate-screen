/// "All fonts…": every font as a card with the sample in it, filters by
/// what a font suits, and the catalog's fonts to download by a button (the
/// owner's wish of 2026-12-05). Tapping a font the program has chooses it.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../render/font_catalog.dart';
import '../../render/text_renderer.dart' show defaultFontFamily;
import '../../state/app_state.dart';
import 'font_picker.dart';
import 'fonts.dart';

/// Shows the gallery with [selected] marked; the font setting chosen ('':
/// the default font), null when closed without a choice.
Future<String?> showFontGallery(BuildContext context, {required String selected}) => showDialog<String>(
  context: context,
  builder: (c) {
    final narrow = MediaQuery.sizeOf(c).width < 600;
    final gallery = FontGallery(selected: selected);
    if (narrow) return Dialog.fullscreen(child: gallery);
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 980, maxHeight: 780), child: gallery),
    );
  },
);

/// Its name in the user's language.
String fontKindLabel(AppLocalizations l, FontKind kind) => switch (kind) {
  FontKind.speech => l.fontKindSpeech,
  FontKind.captions => l.fontKindCaptions,
  FontKind.handwriting => l.fontKindHandwriting,
  FontKind.shouts => l.fontKindShouts,
  FontKind.tech => l.fontKindTech,
  FontKind.own => l.fontKindOwn,
};

/// Which fonts the gallery shows.
enum FontPlace { all, favorites, here, catalog }

/// One card: a font the program has ([setting]) or a catalog font to
/// download ([catalog] without [setting]).
class _Entry {
  const _Entry(this.name, this.kind, {this.setting, this.catalog});

  final String name;
  final FontKind kind;
  final String? setting;
  final CatalogFont? catalog;
}

class FontGallery extends ConsumerStatefulWidget {
  const FontGallery({super.key, required this.selected});

  final String selected;

  @override
  ConsumerState<FontGallery> createState() => _FontGalleryState();
}

class _FontGalleryState extends ConsumerState<FontGallery> {
  var _place = FontPlace.all;
  FontKind? _kind;
  var _all = false;

  List<_Entry> _entries(List<String> added) {
    final have = {for (final f in added) p.basename(f)};
    return [
      for (final f in availableFonts()) _Entry(fontLabel(f), fontKindOf(f), setting: f == defaultFontFamily ? '' : f),
      for (final f in added) _Entry(fontLabel(f), fontKindOf(f), setting: f, catalog: catalogFontOfFile(p.basename(f))),
      for (final c in fontCatalog)
        if (!have.contains(c.fileName)) _Entry(c.family, c.kind, catalog: c),
    ];
  }

  Future<void> _download(CatalogFont font) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(fontDownloadsProvider.notifier).start(font);
    } on Object catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(l.fontDownloadFailed(font.family, '$e')), showCloseIcon: true));
      rethrow;
    }
  }

  void _star(String setting, bool starred) =>
      unawaited(ref.read(settingsProvider.notifier).change((s) => s.starFont(setting, starred)));

  /// Deletes the added or downloaded font [path] after asking; unstarred,
  /// and no more the text's font.
  Future<void> _delete(String path) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.fontDeleteAsk(fontLabel(path))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('font/delete_yes'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.fontDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (!ref.read(addedFontsProvider.notifier).remove(path)) {
      // Kept by another program: the settings stay as they are, the card too.
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(l.fontDeleteBusy(fontLabel(path))), showCloseIcon: true));
      return;
    }
    await ref.read(settingsProvider.notifier).change((s) {
      s.starFont(path, false);
      if (s.render.fontFamily == path) s.render = s.render.copyWith(fontFamily: '');
    });
  }

  Future<void> _downloadAll(List<CatalogFont> fonts) async {
    setState(() => _all = true);
    try {
      for (final f in fonts) {
        if (!mounted) return;
        await _download(f);
      }
    } on Object {
      // Told by _download; the rest wait for another try.
    } finally {
      if (mounted) setState(() => _all = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final added = ref.watch(addedFontsProvider);
    final downloads = ref.watch(fontDownloadsProvider);
    final favs = ref.watch(settingsProvider.select((s) => s.fontFavorites));
    bool starred(_Entry e) => e.setting != null && favs.contains(e.setting);
    // The starred first, in the order starred.
    final listed = _entries(added);
    final all = [for (final f in favs) ...listed.where((e) => e.setting == f), ...listed.where((e) => !starred(e))];
    final missing = [
      for (final e in all)
        if (e.setting == null) e.catalog!,
    ];
    final shown = [
      for (final e in all)
        if ((_kind == null || e.kind == _kind) &&
            switch (_place) {
              FontPlace.all => true,
              FontPlace.favorites => starred(e),
              FontPlace.here => e.setting != null,
              FontPlace.catalog => e.catalog != null,
            })
          e,
    ];
    final kinds = {for (final e in all) e.kind};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
          child: Row(
            children: [
              Expanded(child: Text(l.fontGalleryTitle, style: theme.textTheme.titleLarge)),
              IconButton(
                key: const ValueKey('font/gallery_close'),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        // All but the title scrolls: on a phone the filters take room too.
        Expanded(
          child: CustomScrollView(
            slivers: [
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                sliver: SliverToBoxAdapter(child: FontSampleField(dense: true)),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverToBoxAdapter(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final place in FontPlace.values)
                        ChoiceChip(
                          key: ValueKey('font/place/${place.name}'),
                          label: Text(switch (place) {
                            FontPlace.all => l.fontPlaceAll,
                            FontPlace.favorites => l.fontPlaceFavorites,
                            FontPlace.here => l.fontPlaceHere,
                            FontPlace.catalog => l.fontPlaceCatalog,
                          }),
                          selected: _place == place,
                          onSelected: (_) => setState(() => _place = place),
                        ),
                      const SizedBox(width: 8),
                      for (final kind in FontKind.values)
                        if (kinds.contains(kind))
                          FilterChip(
                            key: ValueKey('font/kind/${kind.name}'),
                            label: Text(fontKindLabel(l, kind)),
                            selected: _kind == kind,
                            onSelected: (on) => setState(() => _kind = on ? kind : null),
                          ),
                    ],
                  ),
                ),
              ),
              if (missing.isNotEmpty && (_place == FontPlace.all || _place == FontPlace.catalog))
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
                  sliver: SliverToBoxAdapter(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(l.fontCatalogNote, style: theme.textTheme.bodySmall),
                        TextButton.icon(
                          key: const ValueKey('font/download_all'),
                          onPressed: _all ? null : () => unawaited(_downloadAll(missing)),
                          icon: const Icon(Icons.download_outlined),
                          label: Text(l.fontDownloadAll(megabytes(missing.fold(0, (s, f) => s + f.size)))),
                        ),
                      ],
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
              if (shown.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(child: Text(l.fontNoneHere)),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 340,
                      mainAxisExtent: 128,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: shown.length,
                    itemBuilder: (context, i) {
                      final e = shown[i];
                      return _FontCard(
                        entry: e,
                        selected: e.setting != null && e.setting == widget.selected,
                        progress: e.catalog == null ? null : downloads[e.catalog!.family],
                        onChoose: () => Navigator.pop(context, e.setting),
                        onDownload: () => unawaited(_download(e.catalog!).catchError((Object _) {})),
                        starred: starred(e),
                        onStar: e.setting == null ? null : () => _star(e.setting!, !starred(e)),
                        onDelete: e.setting != null && added.contains(e.setting)
                            ? () => unawaited(_delete(e.setting!))
                            : null,
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FontCard extends ConsumerWidget {
  const _FontCard({
    required this.entry,
    required this.selected,
    required this.progress,
    required this.onChoose,
    required this.onDownload,
    this.starred = false,
    this.onStar,
    this.onDelete,
  });

  final _Entry entry;
  final bool selected;
  final double? progress;
  final VoidCallback onChoose;
  final VoidCallback onDownload;
  final bool starred;

  /// Null: a font to download (starred once it is the program's).
  final VoidCallback? onStar;

  /// Null: not a font of the fonts folder.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final setting = entry.setting;
    final catalog = entry.catalog;
    final Widget sample;
    if (setting != null) {
      sample = FontName(
        setting,
        label: fontSampleText(ref, l),
        maxLines: 2,
        style: TextStyle(fontSize: 22, height: 1.15, color: scheme.onSurface),
      );
    } else {
      // Not downloaded yet: the picture of it.
      sample = Image.asset(
        catalog!.preview,
        height: 26,
        alignment: Alignment.centerLeft,
        color: scheme.onSurface,
        colorBlendMode: BlendMode.srcIn,
        errorBuilder: (_, _, _) => Text(catalog.family, style: const TextStyle(fontSize: 22)),
      );
    }
    return Card(
      key: ValueKey('font/card/${entry.name}'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
      ),
      child: InkWell(
        onTap: setting != null ? onChoose : (progress == null ? onDownload : null),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  Text(fontKindLabel(l, entry.kind), style: theme.textTheme.labelSmall),
                  if (selected) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.check_circle, size: 18, color: scheme.primary),
                  ],
                  if (onStar != null)
                    _CardIcon(
                      key: ValueKey('font/star/${entry.name}'),
                      tooltip: starred ? l.fontUnstar : l.fontStar,
                      icon: starred ? Icons.star : Icons.star_border,
                      color: starred ? Colors.amber.shade700 : null,
                      onPressed: onStar!,
                    ),
                  if (onDelete != null)
                    _CardIcon(
                      key: ValueKey('font/delete/${entry.name}'),
                      tooltip: l.fontDelete,
                      icon: Icons.delete_outline,
                      onPressed: onDelete!,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: sample),
              ),
              if (setting == null)
                progress != null
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: LinearProgressIndicator(value: progress! > 0 ? progress : null),
                      )
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: ValueKey('font/download/${entry.name}'),
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.zero),
                          onPressed: onDownload,
                          icon: const Icon(Icons.download_outlined, size: 18),
                          label: Text(l.fontDownload(megabytes(catalog!.size))),
                        ),
                      ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small button in a card's top row.
class _CardIcon extends StatelessWidget {
  const _CardIcon({super.key, required this.tooltip, required this.icon, required this.onPressed, this.color});

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon, size: 18, color: color),
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 30, height: 26),
  );
}
