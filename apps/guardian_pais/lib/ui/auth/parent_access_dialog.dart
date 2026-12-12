import 'package:flutter/material.dart';

import '../../services/api_service.dart';

Future<bool?> showParentAccessDialog(BuildContext context) {
  final formKey = GlobalKey<FormState>();
  final emailPattern = RegExp(r'^\S+@\S+\.\S+$');
  var email = '';
  var password = '';
  var submitting = false;
  String? error;
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (dialogContext, setDialogState) {
        Future<void> submit({required bool register}) async {
          if (submitting || !formKey.currentState!.validate()) return;
          setDialogState(() {
            submitting = true;
            error = null;
          });
          final submittedEmail = email.trim();
          final submittedPassword = password.trim();
          try {
            if (register) {
              await ApiService.register(submittedEmail, submittedPassword);
            }
            await ApiService.login(submittedEmail, submittedPassword);
            if (dialogContext.mounted) Navigator.of(dialogContext).pop(true);
          } catch (failure) {
            if (!dialogContext.mounted) return;
            setDialogState(() {
              submitting = false;
              error = switch (failure) {
                ApiRequestException(status: 401) =>
                  'Confira o e-mail e a senha e tente entrar novamente.',
                ApiRequestException(message: 'Conta já cadastrada') =>
                  'Este e-mail já está cadastrado. Toque em Entrar.',
                ApiRequestException(status: 400) =>
                  'Confira o formato do e-mail e o tamanho da senha.',
                _ => 'Não foi possível acessar a API. Tente novamente.',
              };
            });
          }
        }

        return PopScope(
          canPop: !submitting,
          child: AlertDialog(
            title: const Text('Acesso do responsável'),
            scrollable: true,
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    enabled: !submitting,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'E-mail'),
                    onChanged: (value) => email = value,
                    validator: (value) {
                      final address = value?.trim() ?? '';
                      if (address.length > 120 ||
                          !emailPattern.hasMatch(address)) {
                        return 'Informe um e-mail válido.';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    enabled: !submitting,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Senha (mínimo 12 caracteres)',
                    ),
                    onChanged: (value) => password = value,
                    validator: (value) {
                      final size = (value ?? '').trim().length;
                      if (size < 12 || size > 256) {
                        return 'Use de 12 a 256 caracteres.';
                      }
                      return null;
                    },
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error!,
                        style: TextStyle(
                            color: Theme.of(dialogContext).colorScheme.error),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    submitting ? null : () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: submitting ? null : () => submit(register: true),
                child: const Text('Cadastrar'),
              ),
              FilledButton(
                onPressed: submitting ? null : () => submit(register: false),
                child: Text(submitting ? 'Aguarde…' : 'Entrar'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
