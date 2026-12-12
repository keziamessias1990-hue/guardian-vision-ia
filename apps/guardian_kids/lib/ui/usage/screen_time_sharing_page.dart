import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/guardian_api.dart';

class ScreenTimeSharingPage extends StatefulWidget {
  const ScreenTimeSharingPage({super.key});

  @override
  State<ScreenTimeSharingPage> createState() => _ScreenTimeSharingPageState();
}

class _ScreenTimeSharingPageState extends State<ScreenTimeSharingPage> {
  static const _controls = MethodChannel('guardian/notification_controls');
  bool _sending = false;
  String? _feedback;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _share() async {
    setState(() {
      _sending = true;
      _feedback = null;
    });
    try {
      final granted = await _controls.invokeMethod<bool>('usageAccess');
      if (granted != true) {
        await _controls.invokeMethod<void>('usageAccessSettings');
        if (mounted) {
          setState(
            () => _feedback = 'Conceda o acesso ao uso ao Guardian Kids e toque em enviar novamente.',
          );
        }
        return;
      }
      await GuardianApi.shareScreenTime();
      if (mounted) {
        setState(() => _feedback = 'Resumo enviado ao Guardian Pais.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _feedback = 'Não foi possível enviar. Confira o vínculo, a proteção ativa e a conexão.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final linked = GuardianApi.deviceToken != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Meu tempo de tela')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Envie ao seu responsável o tempo de uso de hoje dos aplicativos '
            'autorizados. O Android pede acesso ao uso. O resumo contém apenas '
            'a duração por app.',
          ),
          const SizedBox(height: 16),
          if (!_supported)
            const Text('O envio está disponível no Android.')
          else if (!linked)
            const Text('Vincule este aparelho ao Guardian Pais para enviar.')
          else
            FilledButton(
              onPressed: _sending ? null : _share,
              child: Text(_sending ? 'Enviando…' : 'Enviar resumo de hoje'),
            ),
          if (_feedback != null) Text(_feedback!),
        ],
      ),
    );
  }
}
