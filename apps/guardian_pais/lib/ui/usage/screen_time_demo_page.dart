import 'package:flutter/material.dart';

class ScreenTimeDemoPage extends StatefulWidget {
  const ScreenTimeDemoPage({super.key});

  @override
  State<ScreenTimeDemoPage> createState() => _ScreenTimeDemoPageState();
}

enum _Period { today, week }

class _ScreenTimeDemoPageState extends State<ScreenTimeDemoPage> {
  _Period _period = _Period.today;

  static const _apps = [
    (name: 'Roblox', today: 40, week: 205),
    (name: 'YouTube', today: 25, week: 160),
    (name: 'Telegram', today: 10, week: 55),
  ];

  String _duration(int minutes) {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    if (hours == 0) return '$minutes min';
    if (remainder == 0) return '$hours h';
    return '$hours h $remainder min';
  }

  @override
  Widget build(BuildContext context) {
    final usage = _apps.map((app) => (
          name: app.name,
          minutes: _period == _Period.today ? app.today : app.week,
        ));
    final total = usage.fold(0, (sum, app) => sum + app.minutes);
    return Scaffold(
      appBar: AppBar(title: const Text('Tempo de tela')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Demonstração · Dados fictícios'),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Perfil de exemplo'),
            subtitle: Text('Dispositivo Android fictício'),
          ),
          SegmentedButton<_Period>(
            segments: const [
              ButtonSegment(value: _Period.today, label: Text('Hoje')),
              ButtonSegment(value: _Period.week, label: Text('Últimos 7 dias')),
            ],
            selected: {_period},
            onSelectionChanged: (selection) {
              setState(() => _period = selection.single);
            },
          ),
          const SizedBox(height: 16),
          ListTile(
              title: const Text('Tempo total'),
              trailing: Text(_duration(total))),
          for (final app in usage)
            ListTile(
                title: Text(app.name), trailing: Text(_duration(app.minutes))),
        ],
      ),
    );
  }
}
