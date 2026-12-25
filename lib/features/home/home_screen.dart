import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

import '../../app/app_controller.dart';
import '../../app/app_scope.dart';
import '../../data/app_database.dart';
import '../../data/app_settings.dart';
import '../../data/repositories.dart';
import '../../platform/native_status.dart';
import '../common/formatting.dart';
import '../common/manual_entry_sheet.dart';
import '../common/status_tile.dart';
import '../common/totals_view.dart';
import '../history/transaction_detail_screen.dart';
import '../../l10n/strings.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenHistory});

  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.appName),
        actions: [
          IconButton(
            tooltip: s.refreshStatus,
            icon: const Icon(Icons.refresh),
            onPressed: controller.refreshStatus,
          ),
        ],
      ),
      // iOS can't read notifications, so pasting a message is the only way
      // in there. Android detects transactions by itself: no button.
      floatingActionButton: controller.isAndroid
          ? null
          : FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => showManualEntrySheet(context),
              icon: const Icon(Icons.content_paste_go),
              label: Text(s.readMessage),
            ),
      body: ListenableBuilder(
        listenable: Listenable.merge([controller.settings, controller.status]),
        builder: (context, _) {
          final settings = controller.settings.value;
          final status = controller.status.value;
          return RefreshIndicator(
            onRefresh: controller.refreshStatus,
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, controller.isAndroid ? 24 : 96),
              children: [
                if (status.isAndroid &&
                    status.lastForceStopMs > settings.forceStopAcknowledgedMs)
                  _ForceStopBanner(status: status, controller: controller),
                if (!status.isAndroid) const _IosInfoCard(),
                _MasterSwitchCard(settings: settings, status: status),
                const SizedBox(height: 16),
                _StatsRow(controller: controller, onOpenHistory: onOpenHistory),
                const SizedBox(height: 16),
                if (status.isAndroid) ...[
                  _StatusCard(settings: settings, status: status),
                  const SizedBox(height: 16),
                  _SelectedAppsCard(controller: controller, settings: settings),
                ] else
                  _VoiceOnlyStatusCard(settings: settings, status: status),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MasterSwitchCard extends StatelessWidget {
  const _MasterSwitchCard({required this.settings, required this.status});

  final AppSettings settings;
  final NativeStatus status;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final s = S.of(context);
    final on = settings.monitoringEnabled;
    final working = on && (!status.isAndroid || status.backgroundActive);
    final String subtitle;
    if (!on) {
      subtitle = s.statusPaused;
    } else if (!status.isAndroid) {
      subtitle = s.statusPasteToHear;
    } else if (status.backgroundActive) {
      subtitle = settings.announcementsEnabled
          ? s.statusListening
          : s.statusSilent;
    } else {
      subtitle = s.statusNeedsAccess;
    }
    final background = on
        ? (working ? scheme.primaryContainer : scheme.tertiaryContainer)
        : scheme.surfaceContainerHighest;
    final foreground = on
        ? (working ? scheme.onPrimaryContainer : scheme.onTertiaryContainer)
        : scheme.onSurfaceVariant;
    return Card(
      color: background,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => controller.setSetting(SettingKeys.monitoringEnabled, !on),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(on ? Icons.hearing : Icons.hearing_disabled,
                  size: 44, color: foreground),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(on ? s.appIsOn : s.appIsOff,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(color: foreground, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: foreground)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Transform.scale(
                scale: 1.3,
                child: Switch(
                  value: on,
                  onChanged: (v) =>
                      controller.setSetting(SettingKeys.monitoringEnabled, v),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.controller, required this.onOpenHistory});

  final AppController controller;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = S.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: ListTile(
            onTap: onOpenHistory,
            leading: const Icon(Icons.receipt_long),
            title: Text(s.transactionsDetected),
            trailing: StreamBuilder<int>(
              stream: controller.transactions.watchCount(),
              builder: (context, snap) => Text('${snap.data ?? 0}',
                  style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _LastTransactionCard(controller: controller),
        const SizedBox(height: 12),
        _TodayTotalsCard(controller: controller, onOpenHistory: onOpenHistory),
      ],
    );
  }
}

/// Everything about the most recent transaction.
class _LastTransactionCard extends StatefulWidget {
  const _LastTransactionCard({required this.controller});

  final AppController controller;

  @override
  State<_LastTransactionCard> createState() => _LastTransactionCardState();
}

class _LastTransactionCardState extends State<_LastTransactionCard> {
  // Opened once, not on every rebuild of the Home screen.
  late final Stream<TransactionRow?> _latest =
      widget.controller.transactions.watchLatest();

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final s = S.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: StreamBuilder<TransactionRow?>(
        stream: _latest,
        builder: (context, snap) {
          final row = snap.data;
          if (row == null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Text(s.latestTransaction, style: text.labelLarge),
                ),
                ListTile(
                  title: Text(s.nothingYet),
                  subtitle: Text(s.newTransactionsAppear),
                ),
              ],
            );
          }
          final color = row.isReceived
              ? theme.colorScheme.received
              : theme.colorScheme.sent;
          final channel = switch (row.channel) {
            'sms' => s.sms,
            'notification' => s.channelNotification,
            _ => s.channelManual,
          };
          return InkWell(
            onTap: () => openTransactionDetail(context, row),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(s.latestTransaction, style: text.labelLarge)),
                      IconButton(
                        tooltip: s.announceAgain,
                        icon: const Icon(Icons.volume_up_outlined),
                        onPressed: () => controller.announce(
                          type: row.txType,
                          amountMinor: row.amountMinor,
                          counterparty: row.counterparty,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.14),
                        foregroundColor: color,
                        child: Icon(
                            row.isReceived ? Icons.south_west : Icons.north_east),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(row.isReceived ? s.received : s.sent,
                                style: text.bodyMedium?.copyWith(color: color)),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                '${row.isReceived ? '+' : '−'} '
                                '${formatMoney(row.amountMinor, currency: row.currency)}',
                                style: text.headlineSmall?.copyWith(
                                    color: color, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _InfoLine(
                    icon: Icons.person_outline,
                    label: row.isReceived ? s.sender : s.recipient,
                    value: row.counterparty ?? s.unknown,
                  ),
                  _InfoLine(
                    icon: Icons.schedule,
                    label: s.dateAndTime,
                    value: formatDateTime(row.timestampMs, s.locale),
                  ),
                  _InfoLine(
                    icon: Icons.apps,
                    label: s.source,
                    value: row.sourceLabel,
                  ),
                  _InfoLine(
                    icon: Icons.notifications_none,
                    label: s.detectedVia,
                    value: channel,
                  ),
                  _InfoLine(
                    icon: Icons.record_voice_over_outlined,
                    label: s.announced,
                    value: row.announced ? s.yes : s.no,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 6, end: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: muted),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: Text(label, style: text.bodySmall?.copyWith(color: muted)),
          ),
          Expanded(child: Text(value, style: text.bodyMedium)),
        ],
      ),
    );
  }
}

/// Today's received and sent totals.
class _TodayTotalsCard extends StatefulWidget {
  const _TodayTotalsCard({required this.controller, required this.onOpenHistory});

  final AppController controller;
  final VoidCallback onOpenHistory;

  @override
  State<_TodayTotalsCard> createState() => _TodayTotalsCardState();
}

class _TodayTotalsCardState extends State<_TodayTotalsCard> {
  DateRange? _day;
  Stream<PeriodTotals>? _totals;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    // Reopened only when the date changes (after midnight).
    final day = DateRange.day(DateTime.now());
    if (_day != day) {
      _day = day;
      _totals = widget.controller.transactions.watchTotals(day);
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onOpenHistory,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(s.todaysTotal,
                        style: Theme.of(context).textTheme.labelLarge),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 12),
              StreamBuilder<PeriodTotals>(
                stream: _totals,
                builder: (context, snap) =>
                    TotalsView(totals: snap.data ?? PeriodTotals.zero),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.settings, required this.status});

  final AppSettings settings;
  final NativeStatus status;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final bridge = controller.bridge;
    final s = S.of(context);

    final StatusTile listener;
    if (!status.notificationAccess) {
      listener = StatusTile(
        icon: Icons.sync,
        title: s.backgroundService,
        subtitle: s.serviceNotRunning,
        level: StatusLevel.error,
      );
    } else if (status.listenerConnected) {
      listener = StatusTile(
        icon: Icons.sync,
        title: s.backgroundService,
        subtitle: s.serviceConnected,
        level: StatusLevel.ok,
      );
    } else {
      listener = StatusTile(
        icon: Icons.sync_problem,
        title: s.backgroundService,
        subtitle: s.serviceDisconnected,
        level: StatusLevel.warning,
        actionLabel: s.reconnect,
        onAction: () async {
          await bridge.rebindListener();
          await Future<void>.delayed(const Duration(seconds: 2));
          await controller.refreshStatus();
        },
      );
    }

    final voiceOk = status.ttsAvailable && settings.announcementsEnabled;
    String voiceSubtitle;
    if (!settings.announcementsEnabled) {
      voiceSubtitle = s.announcementsOffInSettings;
    } else if (!status.ttsAvailable) {
      voiceSubtitle = s.noTtsEngine;
    } else if (status.mediaVolumeMuted) {
      voiceSubtitle = s.mediaMuted;
    } else if (settings.language.code == 'ur' && !status.urduVoiceAvailable) {
      voiceSubtitle = s.urduVoiceMissing;
    } else {
      voiceSubtitle = s.announcingIn(settings.language.code == 'ur');
    }

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(s.status),
          ),
          listener,
          StatusTile(
            icon: Icons.notifications_active_outlined,
            title: s.notificationAccess,
            subtitle: status.notificationAccess
                ? s.granted
                : s.notificationAccessNeeded,
            level: status.notificationAccess ? StatusLevel.ok : StatusLevel.error,
            actionLabel: status.notificationAccess ? null : s.allow,
            onAction: bridge.openNotificationAccessSettings,
          ),
          StatusTile(
            icon: Icons.record_voice_over_outlined,
            title: s.voiceAnnouncements,
            subtitle: voiceSubtitle,
            level: !settings.announcementsEnabled
                ? StatusLevel.neutral
                : !voiceOk
                    ? StatusLevel.error
                    : status.mediaVolumeMuted ||
                            (settings.language.code == 'ur' &&
                                !status.urduVoiceAvailable)
                        ? StatusLevel.warning
                        : StatusLevel.ok,
          ),
          StatusTile(
            icon: Icons.battery_saver_outlined,
            title: s.batteryOptimisation,
            subtitle: status.batteryOptimizationIgnored
                ? s.unrestricted
                : s.batteryRestricted,
            level: status.batteryOptimizationIgnored
                ? StatusLevel.ok
                : StatusLevel.warning,
            actionLabel: status.batteryOptimizationIgnored ? null : s.fix,
            onAction: bridge.openBatteryOptimizationSettings,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _VoiceOnlyStatusCard extends StatelessWidget {
  const _VoiceOnlyStatusCard({required this.settings, required this.status});

  final AppSettings settings;
  final NativeStatus status;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Card(
      child: StatusTile(
        icon: Icons.record_voice_over_outlined,
        title: s.voiceAnnouncements,
        subtitle: settings.announcementsEnabled ? s.on : s.off,
        level: settings.announcementsEnabled ? StatusLevel.ok : StatusLevel.neutral,
      ),
    );
  }
}

class _SelectedAppsCard extends StatelessWidget {
  const _SelectedAppsCard({required this.controller, required this.settings});

  final AppController controller;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.monitoredSources),
            const SizedBox(height: 12),
            StreamBuilder<List<MonitoredAppRow>>(
              stream: controller.monitoredApps.watch(),
              builder: (context, snap) {
                final apps = (snap.data ?? const <MonitoredAppRow>[])
                    .where((a) => a.enabled)
                    .toList();
                final chips = <Widget>[
                  for (final app in apps)
                    Chip(
                        avatar: const Icon(Icons.notifications, size: 18),
                        label: Text(app.label)),
                ];
                if (chips.isEmpty) {
                  return Text(s.noSources);
                }
                return Wrap(spacing: 8, runSpacing: 8, children: chips);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ForceStopBanner extends StatelessWidget {
  const _ForceStopBanner({required this.status, required this.controller});

  final NativeStatus status;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: MaterialBanner(
        leading: const Icon(Icons.info_outline),
        content: Text(
            s.forceStopped(formatDateTime(status.lastForceStopMs, s.locale))),
        actions: [
          TextButton(
            onPressed: () => controller.setSetting(
                SettingKeys.forceStopAcknowledgedMs, status.lastForceStopMs),
            child: Text(s.ok),
          ),
        ],
      ),
    );
  }
}

class _IosInfoCard extends StatelessWidget {
  const _IosInfoCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        color: scheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            S.of(context).iosInfo,
            style: TextStyle(color: scheme.onSecondaryContainer),
          ),
        ),
      ),
    );
  }
}
