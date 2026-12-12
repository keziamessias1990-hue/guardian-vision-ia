import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ProtectionStatus {
  const ProtectionStatus({
    this.sources = const [],
    this.access = false,
    this.connected = false,
    this.indicatorAllowed = false,
    this.linkRevoked = false,
    this.resumePending = false,
    this.policyStatus,
    this.deliveryStatus,
  });

  factory ProtectionStatus.fromPlatform(Map<String, Object?> data) {
    return ProtectionStatus(
      sources: List.unmodifiable(
          (data['sources'] as List?)?.whereType<String>() ?? const <String>[]),
      access: data['access'] == true,
      connected: data['connected'] == true,
      indicatorAllowed: data['indicatorAllowed'] == true,
      linkRevoked: data['linkRevoked'] == true,
      resumePending: data['resumePending'] == true,
      policyStatus: data['policyStatus'] as String?,
      deliveryStatus: data['deliveryStatus'] as String?,
    );
  }

  final List<String> sources;
  final bool access;
  final bool connected;
  final bool indicatorAllowed;
  final bool linkRevoked;
  final bool resumePending;
  final String? policyStatus;
  final String? deliveryStatus;
}

class AndroidProtectionService {
  static const _channel = MethodChannel('guardian/notification_controls');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<ProtectionStatus?> status() async {
    final data = await _channel.invokeMapMethod<String, Object?>('status');
    return data == null ? null : ProtectionStatus.fromPlatform(data);
  }

  static Future<Object?> stop() async {
    return isSupported ? _channel.invokeMethod<Object?>('stop') : null;
  }

  static Future<bool?> restore(List<String> sources, String token) {
    return _channel.invokeMethod<bool>('restoreProtection', {
      'sources': sources,
      'deviceToken': token,
    });
  }

  static Future<bool?> start({
    required List<String> sources,
    required String? childId,
    required String? token,
  }) {
    return _channel.invokeMethod<bool>('start', {
      'sources': sources,
      'childId': childId,
      'deviceToken': token,
    });
  }

  static Future<Object?> openAccessSettings() =>
      _channel.invokeMethod('access');

  static Future<Object?> requestIndicatorPermission() =>
      _channel.invokeMethod('indicatorPermission');
}
