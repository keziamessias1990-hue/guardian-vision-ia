import 'package:flutter/material.dart';

import '../../services/api_service.dart';

const _sourceNames = {
  'com.whatsapp': 'WhatsApp',
  'com.discord': 'Discord',
  'org.telegram.messenger': 'Telegram',
  'com.roblox.client': 'Roblox',
};

class ScreenTimeTab extends StatefulWidget {
  const ScreenTimeTab({
    super.key,
    required this.signedIn,
    required this.children,
    required this.onSignIn,
  });

  final bool signedIn;
  final List<ApiChild> children;
  final Future<void> Function() onSignIn;

  @override
  State<ScreenTimeTab> createState() => _ScreenTimeTabState();
}

class _ScreenTimeTabState extends State<ScreenTimeTab> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final children = widget.children
        .where((child) => child.status == 'linked')
        .toList();
    final chosen =
        children.where((child) => child.id == _selected).firstOrNull ??
        children.firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Tempo de tela', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('Uso dos aplicativos autorizados no Android vinculado.'),
        const SizedBox(height: 16),
        if (!widget.signedIn)
          FilledButton(
            onPressed: widget.onSignIn,
            child: const Text('Acessar conta'),
          )
        else if (chosen == null)
          const Text(
            'Vincule um perfil no Guardian Kids para receber o resumo.',
          )
        else ...[
          DropdownButton<String>(
            value: chosen.id,
            isExpanded: true,
            items: [
              for (final child in children)
                DropdownMenuItem(value: child.id, child: Text(child.name)),
            ],
            onChanged: (value) => setState(() => _selected = value),
          ),
          _ScreenTimeReportView(key: ValueKey(chosen.id), childId: chosen.id),
        ],
      ],
    );
  }
}

class _ScreenTimeReportView extends StatefulWidget {
  const _ScreenTimeReportView({super.key, required this.childId});

  final String childId;

  @override
  State<_ScreenTimeReportView> createState() => _ScreenTimeReportViewState();
}

class _ScreenTimeReportViewState extends State<_ScreenTimeReportView> {
  late Future<Map<String, dynamic>?> _report = _load();

  Future<Map<String, dynamic>?> _load() async {
    final response = await ApiService.request(
      'children/${widget.childId}/screen-time',
    );
    return response['report'] as Map<String, dynamic>?;
  }

  String _duration(int seconds) {
    final elapsed = Duration(seconds: seconds);
    if (elapsed.inHours > 0) {
      return '${elapsed.inHours} h ${elapsed.inMinutes.remainder(60)} min';
    }
    if (elapsed.inMinutes > 0) {
      return '${elapsed.inMinutes} min ${elapsed.inSeconds.remainder(60)} s';
    }
    return '${elapsed.inSeconds} s';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => setState(() => _report = _load()),
            icon: const Icon(Icons.refresh),
            label: const Text('Atualizar'),
          ),
        ),
        FutureBuilder<Map<String, dynamic>?>(
          future: _report,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return const Text(
                'Não foi possível consultar o resumo. Toque em Atualizar.',
              );
            }
            final report = snapshot.data;
            if (report == null) {
              return const Text(
                'Aguardando resumo. No Guardian Kids, abra Enviar tempo de tela.',
              );
            }
            final reportedAt = DateTime.parse(report['reportedAt'] as String)
                .toLocal();
            final apps = (report['apps'] as List).cast<Map<String, dynamic>>()
              ..sort(
                (a, b) => (b['seconds'] as int).compareTo(a['seconds'] as int),
              );
            final total = apps.fold(
              0,
              (sum, app) => sum + (app['seconds'] as int),
            );
            final locale = MaterialLocalizations.of(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Resumo de ${locale.formatShortDate(reportedAt)}'),
                Text(
                  'Recebido às ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(reportedAt))}',
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Uso somado dos apps'),
                  trailing: Text(_duration(total)),
                ),
                for (final app in apps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_sourceNames[app['source']] ?? app['source']} · ${_duration(app['seconds'] as int)}',
                        ),
                        LinearProgressIndicator(
                          value: total == 0
                              ? 0
                              : (app['seconds'] as int) / total,
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
