import 'package:flutter/material.dart';

class ScreenTimeDemoPage extends StatelessWidget {
  const ScreenTimeDemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meu tempo de tela')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          Text('Demonstração · Dados fictícios'),
          SizedBox(height: 8),
          Text('Veja um exemplo de quanto tempo você usou cada app.'),
          SizedBox(height: 16),
          ListTile(title: Text('Hoje · Exemplo'), trailing: Text('1 h 15 min')),
          ListTile(title: Text('Roblox'), trailing: Text('40 min')),
          ListTile(title: Text('YouTube'), trailing: Text('25 min')),
          ListTile(title: Text('Telegram'), trailing: Text('10 min')),
        ],
      ),
    );
  }
}
