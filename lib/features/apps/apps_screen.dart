import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_database.dart';
import '../../platform/native_bridge.dart';
import '../../l10n/strings.dart';

/// Choose which sources are monitored. Notifications from apps that are not
/// selected are discarded by the native listener without reading their text.
class AppsScreen extends StatefulWidget {
  const AppsScreen({super.key});

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

class _AppsScreenState extends State<AppsScreen> {
  Future<List<InstalledApp>>? _installed;

  Future<List<InstalledApp>> _loadInstalled() =>
      _installed ??= AppScope.of(context).bridge.getInstalledApps();

  Future<void> _addApp() async {
    final controller = AppScope.of(context);
    final picked = await Navigator.of(context).push<InstalledApp>(
      MaterialPageRoute(builder: (_) => _AppPicker(apps: _loadInstalled())),
    );
    if (picked != null) {
      await controller.monitoredApps.upsert(picked.packageName, picked.label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.navApps)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: _addApp,
        icon: const Icon(Icons.add),
        label: Text(s.addApp),
      ),
      body: FutureBuilder<List<InstalledApp>>(
        future: _loadInstalled(),
        builder: (context, installedSnap) {
          final icons = {
            for (final a in installedSnap.data ?? const <InstalledApp>[])
              a.packageName: a.icon,
          };
          return StreamBuilder<List<MonitoredAppRow>>(
            stream: controller.monitoredApps.watch(),
            builder: (context, snap) {
              final apps = snap.data ?? const <MonitoredAppRow>[];
              return ListView(
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Text(s.appNotifications),
                  ),
                  if (apps.isEmpty)
                    ListTile(
                      title: Text(s.noAppsSelected),
                      subtitle: Text(s.noAppsBody),
                    ),
                  for (final app in apps)
                    ListTile(
                      leading: _AppIcon(bytes: icons[app.packageName]),
                      title: Text(app.label),
                      subtitle: Text(
                        icons.isEmpty || icons.containsKey(app.packageName)
                            ? app.packageName
                            : '${app.packageName} · ${s.notInstalled}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => controller.monitoredApps
                          .setEnabled(app.packageName, !app.enabled),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!app.builtin)
                            IconButton(
                              tooltip: s.remove,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => controller.monitoredApps
                                  .remove(app.packageName),
                            ),
                          Switch(
                            value: app.enabled,
                            onChanged: (v) => controller.monitoredApps
                                .setEnabled(app.packageName, v),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    if (bytes == null) {
      return const CircleAvatar(child: Icon(Icons.notifications));
    }
    return SizedBox.square(
      dimension: 40,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(bytes!, gaplessPlayback: true),
      ),
    );
  }
}

class _AppPicker extends StatefulWidget {
  const _AppPicker({required this.apps});

  final Future<List<InstalledApp>> apps;

  @override
  State<_AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends State<_AppPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: InputDecoration(
              hintText: S.of(context).searchApps, border: InputBorder.none),
          onChanged: (v) => setState(() => _query = v.toLowerCase()),
        ),
      ),
      body: FutureBuilder<List<InstalledApp>>(
        future: widget.apps,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final apps = snap.data!
              .where((a) =>
                  a.label.toLowerCase().contains(_query) ||
                  a.packageName.toLowerCase().contains(_query))
              .toList()
            ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
          return ListView.builder(
            itemCount: apps.length,
            itemBuilder: (context, i) => ListTile(
              leading: _AppIcon(bytes: apps[i].icon),
              title: Text(apps[i].label),
              subtitle: Text(apps[i].packageName),
              onTap: () => Navigator.pop(context, apps[i]),
            ),
          );
        },
      ),
    );
  }
}
