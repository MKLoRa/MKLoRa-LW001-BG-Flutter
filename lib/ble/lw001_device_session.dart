import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../models/ble_device_info.dart';
import 'lw001_app_config.dart';
import 'lw001_ble_client.dart';
import 'lw001_export_data_store.dart';
import 'lw001_protocol_api.dart';

class Lw001DeviceSession {
  Lw001DeviceSession._({
    required this.deviceInfo,
    required this.client,
    required this.protocol,
    required this.deviceInfoApi,
    required this.gpsFixType,
  });

  final BleDeviceInfo deviceInfo;
  final Lw001BleClient client;
  final Lw001ProtocolApi protocol;
  final Lw001DeviceInfoApi deviceInfoApi;
  /// 0 = full GPS fix page, non-zero = L GPS fix page (native GPS_FIX_TYPE).
  final int gpsFixType;
  final Lw001ExportDataStore exportData = Lw001ExportDataStore();

  static Lw001DeviceSession? _active;

  static Lw001DeviceSession? get active => _active;

  static Future<Lw001DeviceSession> connect({
    required BleDeviceInfo deviceInfo,
    String? password,
  }) async {
    final bluetoothDevice = BluetoothDevice.fromId(deviceInfo.id.str);
    final client = Lw001BleClient();

    await client.connectWithRetry(bluetoothDevice);

    if (password != null && password.isNotEmpty) {
      final verified = await client.verifyPassword(password);
      if (!verified) {
        await client.disconnect();
        throw Lw001ProtocolException('Password verification failed');
      }
    }

    final session = Lw001DeviceSession._(
      deviceInfo: deviceInfo,
      client: client,
      protocol: Lw001ProtocolApi(client),
      deviceInfoApi: Lw001DeviceInfoApi(client),
      gpsFixType: Lw001AppConfig.gpsFixType,
    );
    _active = session;
    return session;
  }

  Future<void> disconnect() async {
    await client.disconnect();
    clearActiveIfMatches(this);
  }

  static void clearActiveIfMatches(Lw001DeviceSession session) {
    if (_active == session) {
      _active = null;
    }
  }
}
