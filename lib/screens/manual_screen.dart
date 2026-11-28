import 'package:flutter/material.dart';

import '../core/models.dart';
import '../ui/common.dart';

// Manual de usuario: los mismos temas que la web (dexi-web/app/Support/Manual.php),
// filtrados en el servidor por el menú del usuario (permisos del cargo + plan).

Color _hex(String? hex) {
  final v = int.tryParse((hex ?? '').replaceFirst('#', ''), radix: 16);
  return v == null ? const Color(0xFF0E9F9A) : Color(0xFF000000 | v);
}

/// Color legible para texto en tema claro u oscuro.
Color _ink(BuildContext context, Color c) =>
    Theme.of(context).brightness == Brightness.dark ? Color.lerp(c, Colors.white, .35)! : Color.lerp(c, Colors.black, .18)!;

/// Sin tildes ni mayúsculas, para que «credito» encuentre «crédito».
String _plain(String s) {
  const from = 'áàäâéèëêíìïîóòöôúùüûñÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛÑ';
  const to = 'aaaaeeeeiiiioooouuuunaaaaeeeeiiiioooouuuun';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString().toLowerCase();
}

class ManualScreen extends StatefulWidget {
  const ManualScreen({super.key});

  @override
  State<ManualScreen> createState() => _ManualScreenState();
}

class _ManualScreenState extends State<ManualScreen> {
  final _search = TextEditingController();
  String _term = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Map<String, dynamic> topic) {
    final words = _plain(_term.trim()).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return true;
    final text = _plain([
      topic.str('title'),
      topic.str('menu'),
      topic.str('summary'),
      ...(topic['steps'] as List? ?? const []),
      ...(topic['tips'] as List? ?? const []),
    ].join(' '));
    return words.every(text.contains);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manual de usuario')),
      body: Loader<Map<String, dynamic>>(
        load: () => context.session.api.get('/manual'),
        builder: (context, data, reload) {
          final sections = [
            for (final s in data.list('sections'))
              (s, s.list('topics').where(_matches).toList()),
          ].where((e) => e.$2.isNotEmpty).toList();
          final muted = Theme.of(context).colorScheme.onSurfaceVariant;

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _term = v),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Buscar: cobrar, receta, caja…',
                    isDense: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: _term.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Borrar',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                              _search.clear();
                              _term = '';
                            }),
                          ),
                  ),
                ),
              ),
              if (data.flag('partial'))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    'Este manual muestra solo lo que tu cargo puede usar. Si necesitas otra pantalla, pídesela al administrador de la clínica.',
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                ),
              if (sections.isEmpty)
                EmptyState(icon: Icons.search_off, message: 'No hay temas con «${_term.trim()}». Prueba con otra palabra.'),
              for (final (section, topics) in sections) ...[
                _SectionHeader(label: section.str('label') ?? '', color: _hex(section.str('color'))),
                for (final topic in topics) _TopicTile(topic: topic, color: _hex(section.str('color')), expanded: _term.trim().isNotEmpty),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(letterSpacing: .6, fontWeight: FontWeight.w700, color: _ink(context, color)),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({required this.topic, required this.color, required this.expanded});

  final Map<String, dynamic> topic;
  final Color color;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final steps = [for (final s in topic['steps'] as List? ?? const []) '$s'];
    final tips = [for (final t in topic['tips'] as List? ?? const []) '$t'];
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final label = Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: .6, fontWeight: FontWeight.w700, color: muted);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: .35)),
      ),
      child: ExpansionTile(
        key: PageStorageKey('${topic.str('key')}-$expanded'),
        initiallyExpanded: expanded,
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(Icons.menu_book_outlined, color: color),
        title: Text(topic.str('title') ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(topic.str('summary') ?? '', style: TextStyle(color: muted, fontSize: 13)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PASO A PASO', style: label),
          const SizedBox(height: 6),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    child: Text('${i + 1}.', style: TextStyle(fontWeight: FontWeight.w700, color: _ink(context, color))),
                  ),
                  Expanded(child: Text(steps[i])),
                ],
              ),
            ),
          if (tips.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(10)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('FÍJATE EN', style: label),
                  const SizedBox(height: 6),
                  for (final tip in tips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('•  '),
                          Expanded(child: Text(tip, style: const TextStyle(fontSize: 13.5))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
