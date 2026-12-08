/// What is left of the API key (asked from the service on request) and the
/// usage the program counted on this computer. Not in the original.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../state/app_state.dart';
import '../common/labels.dart';
import 'own_server_key_field.dart' show keySlotLabel;
import '../common/settings_target.dart';

/// The usage counter, read again each time the settings open.
final usageReportProvider = FutureProvider.autoDispose<UsageReport>((ref) => ref.read(servicesProvider).usage.read());

String _locale(BuildContext context) => Localizations.localeOf(context).toString();

/// `0,9962 $`: fractions of a cent stay visible ([moneyDecimals]).
String formatMoney(BuildContext context, double v) =>
    NumberFormat.currency(locale: _locale(context), symbol: r'$', decimalDigits: moneyDecimals(v)).format(v);

String _number(BuildContext context, int v) => NumberFormat.decimalPattern(_locale(context)).format(v);

/// The history of requests, read again each time the settings open.
final _historyProvider = FutureProvider.autoDispose<List<HistoryEntry>>(
  (ref) => ref.read(servicesProvider).history.read(),
);

/// What 10 bubbles cost with [model] of [plugin] by the [entries] of the
/// history that have a price (asking again for the missing ones included);
/// null without them.
({double cost, int requests})? pricePerTenBubbles(List<HistoryEntry> entries, String plugin, String model) {
  var cost = 0.0, blocks = 0, requests = 0;
  for (final e in entries) {
    if (e.plugin != plugin || e.model != model || e.cost == null || e.error.isNotEmpty) continue;
    cost += e.cost!;
    requests++;
    if (!e.again) blocks += e.blocks;
  }
  return blocks == 0 ? null : (cost: cost * 10 / blocks, requests: requests);
}

/// The price hint under a model by key (the owner's idea): what 10 bubbles
/// cost by the earlier requests; nothing before the first one.
class PriceHint extends ConsumerWidget {
  const PriceHint(this.plugin, this.model, {super.key});

  final String plugin;
  final String model;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(_historyProvider).value;
    final price = entries == null || model.trim().isEmpty ? null : pricePerTenBubbles(entries, plugin, model);
    if (price == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        context.l10n.priceHint(_number(context, price.requests), formatMoney(context, price.cost)),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

/// "Check balance": sends only the key, only to [KeyStatusQuery.host], only
/// when pressed.
class KeyStatusPanel extends ConsumerStatefulWidget {
  const KeyStatusPanel(this.info, {super.key, required this.preview, required this.scope});

  final PluginInfo info;
  final KeyStatusQuery preview;
  final Object scope;

  @override
  ConsumerState<KeyStatusPanel> createState() => _KeyStatusPanelState();
}

/// The last built-in answer about each connection's key in this session:
/// the settings opened again show it without asking the service again.
final _lastStatus = <Object, (KeyStatus, DateTime)>{};

class _KeyStatusPanelState extends ConsumerState<KeyStatusPanel> {
  bool _checking = false;
  late final _last = widget.preview.custom ? null : _lastStatus[widget.scope];
  late KeyStatus? _status = _last?.$1;
  String? _error;
  late DateTime? _at = _last?.$2;

  Future<void> _check() async {
    final l = context.l10n;
    final services = ref.read(servicesProvider);
    final settings = readAppSettings(ref);
    final scope = widget.scope;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final config = await services.pluginConfig(widget.info.id, settings);
      final query = widget.info.keyStatus?.call(config);
      if (query == null || !mounted) return;
      if (!query.hasKey) {
        setState(() {
          _status = null;
          _error = l.keyStatusNeedsKey;
        });
        return;
      }
      if (query.custom && widget.info.endpointFor(config) != null) {
        final allowed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(l.keyStatusCheck),
            content: Text(l.requestTemplateStatusConsent(query.host)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(l.cancel)),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(l.keyStatusCheck)),
            ],
          ),
        );
        if (allowed != true || !mounted) return;
      }
      services.appLog.info('key_status_request', {'plugin': widget.info.id, 'host': query.host});
      final status = await query.run();
      services.appLog.info('key_status', {'limit': status.limit, 'remaining': status.remaining});
      final at = DateTime.now();
      if (!query.custom) _lastStatus[scope] = (status, at);
      if (!mounted) return;
      setState(() {
        _status = status;
        _at = at;
      });
    } on TranslationException catch (e) {
      services.appLog.warn('key_status_failed', {'kind': e.kind.name, 'error': e.message});
      if (!mounted) return;
      setState(() {
        _status = null;
        final label = translationErrorLabel(l, e.kind);
        _error = l.keyStatusFailed(
          widget.preview.custom ? l.withDetails(label, services.redactor.redact(e.message)) : label,
        );
      });
    } catch (error, stack) {
      services.appLog.error('key_status_failed', error, stack);
      if (mounted) setState(() => _error = l.keyStatusFailed(l.trErrOther));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final s = _status;
    String money(double v) => formatMoney(context, v);
    // The limit and what is left: the main line.
    final main = s == null || s.fields != null
        ? null
        : s.limit != null
        ? l.keyStatusLimit(money(s.limit!), money(s.used), money(s.remaining ?? s.limit! - s.used))
        : l.keyStatusNoLimit(money(s.used));
    final lines = [
      if (s?.fields case final fields?)
        for (final entry in fields.entries) '${entry.key} · ${entry.value}',
      if (s != null && s.fields == null) ...[
        if (s.label.isNotEmpty) l.keyStatusLabel(s.label),
        main!,
        ...switch (s.freeTier) {
          true => [l.keyStatusFreeTier],
          false => [l.keyStatusPaidTier],
          null => const <String>[],
        },
        l.keyStatusToday(money(s.usedToday), money(s.usedThisMonth)),
        l.keyStatusDelay,
        if (s.limit != null)
          ...switch (s.limitReset) {
            LimitReset.daily => [l.keyStatusResetDaily],
            LimitReset.weekly => [l.keyStatusResetWeekly],
            LimitReset.monthly => [l.keyStatusResetMonthly],
            null => const <String>[],
          },
        if (s.freeRequestsLimit != null) ...[
          l.keyStatusFree(
            '${s.freeRequestsToday ?? 0}',
            '${s.freeRequestsLimit}',
            '${s.freeRequestsLeft ?? s.freeRequestsLimit! - (s.freeRequestsToday ?? 0)}',
          ),
          l.keyStatusFreeNote,
        ],
      ],
      if (s != null && _at != null) l.keyStatusAt(DateFormat.Hm(_locale(context)).format(_at!)),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _checking ? null : _check,
                icon: _checking
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.account_balance_wallet_outlined),
                label: Text(
                  _checking ? l.keyStatusChecking : (_status == null ? l.keyStatusCheck : l.keyStatusRefresh),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      widget.preview.custom
                          ? l.requestTemplateStatusConsent(widget.preview.host)
                          : l.keyStatusHelp(widget.preview.host),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
            ),
          if (lines.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in lines)
                    Text(line, style: line == main ? theme.textTheme.bodyLarge : theme.textTheme.bodySmall),
                ],
              ),
            ),
          // The owner, 2026-12-08: the key's details over the whole screen,
          // all of them, with the server's reply as it came.
          if (s != null)
            TextButton.icon(
              key: const ValueKey('key-status-full'),
              onPressed: () => showKeyStatusFull(
                context,
                host: widget.preview.host,
                lines: lines,
                main: main,
                raw: s.raw,
                refresh: _checking ? null : _check,
              ),
              icon: const Icon(Icons.open_in_full, size: 18),
              label: Text(l.keyStatusFull),
            ),
        ],
      ),
    );
  }
}

/// [s] in one short line (the ball's menu): the fields of the reply, or what
/// is left of the limit / what is spent.
String keyStatusShort(BuildContext context, KeyStatus s) {
  final l = context.l10n;
  String money(double v) => formatMoney(context, v);
  if (s.fields case final fields?) return [for (final e in fields.entries) '${e.key}: ${e.value}'].join(' · ');
  return s.limit != null
      ? l.keyStatusLimit(money(s.limit!), money(s.used), money(s.remaining ?? s.limit! - s.used))
      : l.keyStatusNoLimit(money(s.used));
}

/// The key's details over the whole screen: every line, then the server's
/// whole reply (the key masked), all of it to copy.
Future<void> showKeyStatusFull(
  BuildContext context, {
  required String host,
  required List<String> lines,
  String? main,
  String? raw,
  Future<void> Function()? refresh,
}) => showDialog<void>(
  context: context,
  builder: (dialog) {
    final l = dialog.l10n;
    final theme = Theme.of(dialog);
    final all = [
      ...lines,
      if (raw != null) ...['', l.keyStatusRawTitle, raw],
    ].join('\n');
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.keyStatusFullTitle(host)),
          leading: IconButton(icon: const Icon(Icons.close), tooltip: l.close, onPressed: () => Navigator.pop(dialog)),
          actions: [
            if (refresh != null)
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: l.keyStatusRefresh,
                onPressed: () async {
                  Navigator.pop(dialog);
                  await refresh();
                },
              ),
            TextButton.icon(
              key: const ValueKey('key-status-copy'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: all));
                if (dialog.mounted) {
                  ScaffoldMessenger.of(dialog).showSnackBar(SnackBar(content: Text(l.keyStatusCopied)));
                }
              },
              icon: const Icon(Icons.copy_outlined),
              label: Text(l.keyStatusCopy),
            ),
          ],
        ),
        body: SelectionArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(line, style: line == main ? theme.textTheme.headlineSmall : theme.textTheme.bodyLarge),
                ),
              const Divider(height: 32),
              Text(l.keyStatusRawTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                raw ?? l.keyStatusRawNone,
                style: raw == null
                    ? theme.textTheme.bodyMedium
                    : const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  },
);

/// The usage counted on this computer, per model: today and in total.
class UsagePanel extends ConsumerWidget {
  const UsagePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final report = ref.watch(usageReportProvider).value;
    final keys = selectAppSettings(ref)((s) => s.keysForOwnServer(AppSettings.openRouterKeysId));
    String totals(UsageTotals t) => [
      l.usageRequests(_number(context, t.requests)),
      l.usageTokens('${t.estimated ? '≈' : ''}${_number(context, t.tokens)}'),
      if (t.cost != null) l.usageCost(formatMoney(context, t.cost!)),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.usageHelp, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        if (report != null && report.entries.isEmpty) Text(l.usageNone),
        for (final e in report?.entries ?? const <UsageEntry>[])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    e.model,
                    e.host,
                    // Which API key it was spent from, when there are several.
                    if (e.key case final key? when keys.slots.length > 1 || key.isNotEmpty)
                      keySlotLabel(context, keys, key),
                  ].join(' · '),
                  style: theme.textTheme.titleSmall,
                ),
                Text('${l.usageToday}: ${e.today.isEmpty ? '—' : totals(e.today)}'),
                Text('${l.usageTotal}: ${totals(e.total)}'),
              ],
            ),
          ),
        if (report != null && report.entries.isNotEmpty)
          Row(
            children: [
              if (report.since != null)
                Expanded(
                  child: Text(
                    l.usageSince(DateFormat.yMd(_locale(context)).format(report.since!)),
                    style: theme.textTheme.bodySmall,
                  ),
                )
              else
                const Spacer(),
              TextButton(onPressed: () => _reset(context, ref), child: Text(l.usageReset)),
            ],
          ),
      ],
    );
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.usageResetTitle),
        content: Text(l.usageResetBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.reset)),
        ],
      ),
    );
    if (yes != true) return;
    await ref.read(servicesProvider).usage.reset();
    ref.invalidate(usageReportProvider);
  }
}
