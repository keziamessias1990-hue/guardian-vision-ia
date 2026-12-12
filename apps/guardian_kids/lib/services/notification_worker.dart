import 'dart:async';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../ai/risk_engine.dart';
import 'guardian_api.dart';

const _channel = MethodChannel('guardian/notification_worker');

void startNotificationWorker() {
  final engine = GuardianRiskEngine();
  _channel.setMethodCallHandler((call) async {
    if (call.method != 'analyze') throw MissingPluginException();
    final event = call.arguments as Map;
    final analysis = engine.analyze(event['text'] as String);
    if (!analysis.requiresAttention) return 'ignored';

    return _deliver(
      event['id'] as int,
      event['time'] as int,
      event['eventId'] as String,
      analysis.category,
      analysis.severity,
    );
  });
  unawaited(_startPolicySync());
}

Future<void> _startPolicySync() async {
  await _channel.invokeMethod<void>('ready');
  var syncing = false;

  Future<void> sync() async {
    if (syncing) return;
    syncing = true;
    String? token;
    int? sessionId;
    var status = 'unavailable';
    try {
      token = await _channel.invokeMethod<String>('policyLink');
      if (token == null) return;
      final policy = await GuardianApi.protectionPolicy(token);
      final state = await _channel.invokeMapMethod<String, Object?>('applyPolicy', {
        'deviceToken': token,
        'sources': policy.sources,
      });
      if (state == null) return;
      sessionId = state['id'] as int?;
      await GuardianApi.reportProtection(
        token, state['status'] as String, policy.revision,
      );
      if (sessionId == null ||
          await _channel.invokeMethod<bool>('confirmPolicy', {'id': sessionId}) == true) {
        status = 'synced';
      }
    } on GuardianAlertException catch (error) {
      status = _isTransient(error.status) ? 'unavailable' : 'rejected';
      if (error.status == 401 && token != null) {
        await _channel.invokeMethod<void>('invalidateLink', {
          'deviceToken': token,
        });
      } else if (error.status == 409 && sessionId != null) {
        await _channel.invokeMethod<void>('rejectPolicy', {'id': sessionId});
      }
    } catch (_) {
      // The local authorization expires unless a fresh policy is applied.
    } finally {
      try {
        if (token != null) {
          await _channel.invokeMethod<void>('policyStatus', {'status': status});
        }
      } on PlatformException {
        // The Android service may have stopped during synchronization.
      } finally {
        syncing = false;
      }
    }
  }

  unawaited(sync());
  Timer.periodic(const Duration(seconds: 15), (_) => unawaited(sync()));
}

bool _isTransient(int status) =>
    status == 408 || status == 429 || (status >= 500 && status < 600);

Future<String> _deliver(
  int id,
  int time,
  String eventId,
  String category,
  String severity,
) async {
  final session = await _channel.invokeMapMethod<String, String>('session', {
    'id': id,
  });
  if (session == null) return 'cancelled';
  try {
    await GuardianApi.notificationAlert(
      childId: session['childId']!,
      deviceToken: session['token']!,
      category: category,
      severity: severity,
      occurredAt: DateTime.fromMillisecondsSinceEpoch(time, isUtc: true),
      eventId: eventId,
    );
    return 'delivered';
  } on GuardianAlertException catch (error) {
    if (error.status == 401) {
      await _channel.invokeMethod<void>('unlinked', {'id': id});
      return 'cancelled';
    }
    return _isTransient(error.status) ? 'retry' : 'failed';
  } on TimeoutException {
    return 'retry';
  } on http.ClientException {
    return 'retry';
  } on StateError {
    return 'failed';
  }
}
