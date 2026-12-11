import 'package:flutter/material.dart';

import 'admin_page.dart';
import 'api_client.dart';
import 'dashboard_page.dart';
import 'devices_page.dart';
import 'events_page.dart';
import 'models.dart';

class _Dest {
  final String label;
  final IconData icon;
  final Widget Function() build;
  const _Dest(this.label, this.icon, this.build);
}

/// Estructura responsiva: barra lateral en pantallas anchas, menú en celular.
class AppShell extends StatefulWidget {
  final AppUser user;
  const AppShell({super.key, required this.user});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  List<_Dest> get _dests => [
        _Dest('Panel', Icons.dashboard_outlined, () => const DashboardPage()),
        _Dest('Dispositivos', Icons.memory,
            () => DevicesPage(user: widget.user)),
        _Dest('Bitácora', Icons.list_alt, () => EventsPage(user: widget.user)),
        if (widget.user.isAdmin)
          _Dest('Administración', Icons.admin_panel_settings_outlined,
              () => const AdminPage()),
      ];

  @override
  Widget build(BuildContext context) {
    final dests = _dests;
    if (_index >= dests.length) _index = 0;
    final wide = MediaQuery.of(context).size.width >= 900;
    final body = KeyedSubtree(
        key: ValueKey('page_$_index'), child: dests[_index].build());

    final actions = <Widget>[
      if (MediaQuery.of(context).size.width >= 500)
        Center(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
                '${widget.user.name} · ${widget.user.isAdmin ? "Administrador" : "Usuario"}',
                style: const TextStyle(color: Colors.white70)),
          ),
        ),
      IconButton(
        tooltip: 'Cerrar sesión',
        icon: const Icon(Icons.logout),
        onPressed: () => ApiClient.instance.logout(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(children: const [
          Icon(Icons.water_drop, size: 22),
          SizedBox(width: 8),
          Text('AQUALEAK'),
        ]),
        actions: actions,
      ),
      drawer: wide
          ? null
          : Drawer(
              child: SafeArea(
                child: ListView(
                  children: [
                    for (var i = 0; i < dests.length; i++)
                      ListTile(
                        leading: Icon(dests[i].icon),
                        title: Text(dests[i].label),
                        selected: i == _index,
                        onTap: () {
                          setState(() => _index = i);
                          Navigator.of(context).pop();
                        },
                      ),
                  ],
                ),
              ),
            ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  destinations: [
                    for (final d in dests)
                      NavigationRailDestination(
                          icon: Icon(d.icon), label: Text(d.label)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
    );
  }
}
