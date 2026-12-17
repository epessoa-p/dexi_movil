import 'package:flutter/material.dart';

import '../core/models.dart';
import '../ui/common.dart';
import 'shell.dart';

// Campana: lo que requiere atención en la clínica (se calcula en el servidor
// con plan + permisos y desaparece al resolverse) y las novedades de Dexi.
// Mismos datos que la web (dexi-web/app/Support/Alerts.php).

const _alertIcons = <String, IconData>{
  'out': Icons.inventory_2,
  'low': Icons.trending_down,
  'expired': Icons.event_busy,
  'expiring': Icons.hourglass_bottom,
  'waiting': Icons.weekend,
  'next_mine': Icons.schedule,
  'unconfirmed': Icons.phone_in_talk,
  'lab_late': Icons.diamond,
  'followups': Icons.event_repeat,
  'receivables': Icons.request_quote,
  'payables': Icons.local_shipping,
};

const _updateIcons = <String, IconData>{
  'bi-book': Icons.menu_book,
  'bi-shield-check': Icons.verified_user,
  'bi-magic': Icons.auto_fix_high,
  'bi-bell': Icons.notifications,
  'bi-phone': Icons.phone_iphone,
  'bi-rocket-takeoff': Icons.rocket_launch,
  'bi-bug': Icons.bug_report,
};

Color _tone(String? tone) => switch (tone) {
  'danger' => const Color(0xFFDC3545),
  'warning' => const Color(0xFFE0A800),
  _ => const Color(0xFF0D6EFD),
};

/// Botón con campana y globo rojo para la barra superior.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => NotificationBellState();
}

class NotificationBellState extends State<NotificationBell> with WidgetsBindingObserver {
  int _badge = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    try {
      final data = await context.session.api.get('/notifications');
      if (mounted) setState(() => _badge = data.integer('badge') ?? 0);
    } catch (_) {
      // Sin conexión: la campana queda como estaba.
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final label = _badge > 99 ? '99+' : '$_badge';
    return IconButton(
      tooltip: _badge > 0 ? 'Notificaciones: $_badge pendientes' : 'Notificaciones',
      onPressed: _open,
      icon: Badge(
        isLabelVisible: _badge > 0,
        label: Text(label),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Future<Map<String, dynamic>> _load() async {
    final api = context.session.api;
    final data = await api.get('/notifications');
    // Ya las vio: dejan de contar como nuevas (se resaltan solo esta vez).
    if ((data.integer('unread') ?? 0) > 0) {
      api.post('/notifications/seen').catchError((_) => <String, dynamic>{});
    }
    return data;
  }

  void _openAlert(Map<String, dynamic> alert) {
    final profile = context.session.profile;
    final section = Section.values.asNameMap()[alert.str('section') ?? ''];
    if (section == null || profile == null || !section.allowedFor(profile)) {
      showInfo(context, 'Esto se resuelve desde la web: ${alert.str('title')}.');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => section.screen()));
  }

  @override
  Widget build(BuildContext context) {
    final hasCompany = context.session.profile?.company != null;

    return Scaffold(
      appBar: AppBar(leading: shellMenuButton(context), title: const Text('Notificaciones')),
      body: Loader<Map<String, dynamic>>(
        load: _load,
        builder: (context, data, reload) {
          final alerts = data.list('alerts');
          final updates = data.list('updates');
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (hasCompany) ...[
                const SectionTitle('Requiere atención'),
                if (alerts.isEmpty)
                  const ListTile(
                    leading: Icon(Icons.check_circle_outline, color: Color(0xFF198754)),
                    title: Text('Nada pendiente por atender.'),
                  ),
                for (final a in alerts)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: _tone(a.str('tone')),
                      foregroundColor: Colors.white,
                      child: Icon(_alertIcons[a.str('key')] ?? Icons.notifications, size: 20),
                    ),
                    title: Text(a.str('title') ?? ''),
                    subtitle: a.str('hint') == null ? null : Text(a.str('hint')!),
                    trailing: Chip(
                      label: Text('${a.integer('count') ?? 0}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      backgroundColor: _tone(a.str('tone')),
                      side: BorderSide.none,
                      visualDensity: VisualDensity.compact,
                    ),
                    onTap: () => _openAlert(a),
                  ),
              ],
              const SectionTitle('Novedades de Dexi'),
              if (updates.isEmpty)
                const EmptyState(icon: Icons.auto_awesome, message: 'Aquí verás lo nuevo que llegue a Dexi.'),
              for (final u in updates) _UpdateTile(update: u),
            ],
          );
        },
      ),
    );
  }
}

class _UpdateTile extends StatelessWidget {
  const _UpdateTile({required this.update});

  final Map<String, dynamic> update;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unread = update.flag('unread');
    return Container(
      color: unread ? scheme.primary.withValues(alpha: .07) : null,
      child: ListTile(
        isThreeLine: update.str('body') != null,
        leading: CircleAvatar(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          child: Icon(_updateIcons[update.str('icon')] ?? Icons.auto_awesome, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(update.str('title') ?? '', style: TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.w500)),
            ),
            if (unread) ...[
              const SizedBox(width: 8),
              Badge(label: const Text('Nueva'), backgroundColor: scheme.primary, textColor: scheme.onPrimary),
            ],
          ],
        ),
        subtitle: Text(
          [if (update.str('body') != null) update.str('body')!, fmtAgo(update.date('published_at'))].join('\n'),
        ),
      ),
    );
  }
}
