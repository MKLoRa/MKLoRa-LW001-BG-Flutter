import 'dart:io';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

String hexString(List<int> data) {
  return data
      .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');
}

/// LW001-BG scan response Service Data UUID (AD type 0x16, protocol V1.0.8).
const _lw001AdvServiceUuid = '0000aa02-0000-1000-8000-00805f9b34fb';

class BleDeviceInfo {
  final DeviceIdentifier id;
  final String name;
  final String macAddress;
  final int rssi;
  final int? txPowerLevel;
  final int deviceType;
  final int workMode;
  final int batteryVoltageMv;
  final bool lowPower;
  final bool connectable;
  final List<int> rawServiceData;
  final String ibeaconUuid;
  final int ibeaconMajor;
  final int ibeaconMinor;
  final int measurePower;
  final int lastScanMs;
  final int scanIntervalMs;

  BleDeviceInfo({
    required this.id,
    required this.name,
    required this.macAddress,
    required this.rssi,
    required this.txPowerLevel,
    required this.deviceType,
    required this.workMode,
    required this.batteryVoltageMv,
    required this.lowPower,
    this.connectable = true,
    required this.rawServiceData,
    this.ibeaconUuid = '',
    this.ibeaconMajor = 0,
    this.ibeaconMinor = 0,
    this.measurePower = 0,
    this.lastScanMs = 0,
    this.scanIntervalMs = 0,
  });

  /// MAC from scan response service data (bytes 5~10 after payload header).
  String get advMacAddress => macAddress;

  String get scanIntervalLabel =>
      scanIntervalMs == 0 ? '<->N/A' : '<->${scanIntervalMs}ms';

  BleDeviceInfo copyWith({
    DeviceIdentifier? id,
    String? name,
    String? macAddress,
    int? rssi,
    int? txPowerLevel,
    int? deviceType,
    int? workMode,
    int? batteryVoltageMv,
    bool? lowPower,
    bool? connectable,
    List<int>? rawServiceData,
    String? ibeaconUuid,
    int? ibeaconMajor,
    int? ibeaconMinor,
    int? measurePower,
    int? lastScanMs,
    int? scanIntervalMs,
  }) {
    return BleDeviceInfo(
      id: id ?? this.id,
      name: name ?? this.name,
      macAddress: macAddress ?? this.macAddress,
      rssi: rssi ?? this.rssi,
      txPowerLevel: txPowerLevel ?? this.txPowerLevel,
      deviceType: deviceType ?? this.deviceType,
      workMode: workMode ?? this.workMode,
      batteryVoltageMv: batteryVoltageMv ?? this.batteryVoltageMv,
      lowPower: lowPower ?? this.lowPower,
      connectable: connectable ?? this.connectable,
      rawServiceData: rawServiceData ?? this.rawServiceData,
      ibeaconUuid: ibeaconUuid ?? this.ibeaconUuid,
      ibeaconMajor: ibeaconMajor ?? this.ibeaconMajor,
      ibeaconMinor: ibeaconMinor ?? this.ibeaconMinor,
      measurePower: measurePower ?? this.measurePower,
      lastScanMs: lastScanMs ?? this.lastScanMs,
      scanIntervalMs: scanIntervalMs ?? this.scanIntervalMs,
    );
  }

  static BleDeviceInfo mergeScanUpdate({
    required BleDeviceInfo? previous,
    required BleDeviceInfo parsed,
    required int lastScanMs,
    required int scanIntervalMs,
  }) {
    final raw = _preferLongerPayload(
      previous?.rawServiceData ?? const [],
      parsed.rawServiceData,
    );
    final mac = macFromResponseServiceData(raw);
    return parsed.copyWith(
      macAddress: mac.isNotEmpty ? mac : parsed.macAddress,
      rawServiceData: raw,
      ibeaconUuid: parsed.ibeaconUuid.isNotEmpty
          ? parsed.ibeaconUuid
          : (previous?.ibeaconUuid ?? ''),
      ibeaconMajor: parsed.ibeaconMajor != 0
          ? parsed.ibeaconMajor
          : (previous?.ibeaconMajor ?? 0),
      ibeaconMinor: parsed.ibeaconMinor != 0
          ? parsed.ibeaconMinor
          : (previous?.ibeaconMinor ?? 0),
      measurePower: parsed.measurePower != 0
          ? parsed.measurePower
          : (previous?.measurePower ?? 0),
      lastScanMs: lastScanMs,
      scanIntervalMs: scanIntervalMs,
    );
  }

  static List<int> _preferLongerPayload(List<int> a, List<int> b) {
    if (b.length > a.length) {
      return b;
    }
    if (a.length > b.length) {
      return a;
    }
    final macA = macFromResponseServiceData(a);
    final macB = macFromResponseServiceData(b);
    if (macB.isNotEmpty && macA.isEmpty) {
      return b;
    }
    return a.isNotEmpty ? a : b;
  }

  static bool _isLw001AdvUuid(Guid uuid) {
    return uuid.toString().toLowerCase().contains('aa02');
  }

  /// Skip AD type / 16-bit UUID prefix when embedded in the service-data value.
  static int _payloadOffset(List<int> data) {
    if (data.length >= 3 && data[0] == 0x16) {
      if (data.length >= 4 &&
          ((data[1] == 0x02 && data[2] == 0xAA) ||
              (data[1] == 0xAA && data[2] == 0x02))) {
        return 3;
      }
      return 1;
    }
    if (data.length >= 2 &&
        ((data[0] == 0x02 && data[1] == 0xAA) ||
            (data[0] == 0xAA && data[1] == 0x02))) {
      return 2;
    }
    return 0;
  }

  static List<int> _normalizeServiceDataPayload(List<int> data) {
    final offset = _payloadOffset(data);
    if (offset > 0) {
      return data.sublist(offset);
    }
    return data;
  }

  /// Scan response service data: MAC is 6 bytes after device type / tx power / status / battery.
  static String macFromResponseServiceData(List<int> data) {
    final payload = _normalizeServiceDataPayload(data);
    if (payload.length < 11) {
      return '';
    }
    final macBytes = payload.sublist(5, 11);
    if (macBytes.every((b) => b == 0)) {
      return '';
    }
    return _macFromBytes(macBytes);
  }

  static String _macFromBytes(List<int> macBytes) {
    return macBytes
        .map((b) => (b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');
  }

  static String _formatIbeaconUuid(List<int> uuidBytes) {
    final hex = uuidBytes
        .map((b) => (b & 0xFF).toRadixString(16).padLeft(2, '0'))
        .join();
    if (hex.length != 32) {
      return hex;
    }
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static int _uint16Be(List<int> data, int offset) {
    if (data.length < offset + 2) {
      return 0;
    }
    return ((data[offset] & 0xFF) << 8) | (data[offset + 1] & 0xFF);
  }

  /// iBeacon manufacturer block (23 bytes), aligned with native AdvInfoAnalysisImpl.
  static _IbeaconFields? _parseIbeaconManufacturerPayload(List<int> payload) {
    if (payload.length != 23) {
      return null;
    }
    if (payload[0] != 0x02 || payload[1] != 0x15) {
      return null;
    }
    return _IbeaconFields(
      uuid: _formatIbeaconUuid(payload.sublist(2, 18)),
      major: _uint16Be(payload, 18),
      minor: _uint16Be(payload, 20),
      measurePower: payload[22],
    );
  }

  static _IbeaconFields? _parseIbeaconManufacturer(List<int> bytes) {
    var payload = bytes;
    // flutter_blue_plus `msd` prepends the 2-byte company id.
    if (payload.length == 25) {
      payload = payload.sublist(2);
    }
    return _parseIbeaconManufacturerPayload(payload);
  }

  static _IbeaconFields? _ibeaconFromAdvertisement(AdvertisementData adv) {
    for (final bytes in adv.msd) {
      final parsed = _parseIbeaconManufacturer(bytes);
      if (parsed != null) {
        return parsed;
      }
    }
    // iOS exposes manufacturer payload without company id in `manufacturerData`.
    for (final bytes in adv.manufacturerData.values) {
      final parsed = _parseIbeaconManufacturerPayload(bytes);
      if (parsed != null) {
        return parsed;
      }
    }
    return null;
  }

  /// Find AA02 service-data block; mirrors native ScanRecord.getServiceData() lookup.
  static List<int>? _lw001ServiceDataPayload(AdvertisementData adv) {
    if (adv.serviceData.isNotEmpty) {
      final byUuid = adv.serviceData[Guid(_lw001AdvServiceUuid)];
      if (byUuid != null && byUuid.isNotEmpty) {
        return byUuid;
      }

      for (final entry in adv.serviceData.entries) {
        if (_isLw001AdvUuid(entry.key) && entry.value.isNotEmpty) {
          return entry.value;
        }
      }
    }

    // iOS may embed scan-response service data inside manufacturer bytes.
    for (final bytes in adv.msd) {
      final embedded = _type16FromMsd(bytes);
      if (embedded != null) {
        return embedded;
      }
    }

    return null;
  }

  /// Search manufacturer-specific data for AD type 0x16 + UUID 0xAA02 block.
  static List<int>? _type16FromMsd(List<int> bytes) {
    for (var i = 0; i + 3 <= bytes.length; i++) {
      if (bytes[i] == 0x16 &&
          i + 2 < bytes.length &&
          ((bytes[i + 1] == 0x02 && bytes[i + 2] == 0xAA) ||
              (bytes[i + 1] == 0xAA && bytes[i + 2] == 0x02))) {
        final block = bytes.sublist(i + 1);
        if (block.length >= 3) {
          return block;
        }
      }
    }
    return null;
  }

  static int _powerStateFromStatusByte(int statusByte) {
    final binary = statusByte.toRadixString(2).padLeft(8, '0');
    return int.parse(binary.substring(5, 6));
  }

  static BleDeviceInfo? fromScanResult(
    ScanResult result, {
    BleDeviceInfo? previous,
  }) {
    final adv = result.advertisementData;
    // iOS may deliver AA02 (scan response) and iBeacon (adv packet) separately.
    final data = _lw001ServiceDataPayload(adv) ??
        ((previous != null && previous.rawServiceData.isNotEmpty)
            ? previous.rawServiceData
            : null);
    if (data == null) {
      return null;
    }

    final ibeacon = _ibeaconFromAdvertisement(adv);

    var macAddress = macFromResponseServiceData(data);
    if (macAddress.isEmpty && Platform.isAndroid) {
      macAddress = result.device.remoteId.str.toUpperCase();
    }

    final payload = _normalizeServiceDataPayload(data);
    if (payload.length < 3) {
      return null;
    }

    // Native Android requires iBeacon + AA02 in the same record; iOS splits packets.
    if (Platform.isAndroid && ibeacon == null) {
      return null;
    }

    // Native only checks that AA02 service data exists (deviceType != -1).
    final deviceType = payload[0] & 0xFF;
    final txPower = payload[1];
    final statusByte = payload[2] & 0xFF;
    final workMode = statusByte & 0x03;
    final lowPower = _powerStateFromStatusByte(statusByte) == 1;
    final batteryVoltageMv =
        payload.length >= 5 ? _uint16Be(payload, 3) : 0;

    return BleDeviceInfo(
      id: result.device.remoteId,
      name: adv.advName.isNotEmpty ? adv.advName : result.device.advName,
      macAddress: macAddress,
      rssi: result.rssi,
      txPowerLevel: txPower,
      deviceType: deviceType,
      workMode: workMode,
      batteryVoltageMv: batteryVoltageMv,
      lowPower: lowPower,
      connectable: result.advertisementData.connectable,
      rawServiceData: data,
      ibeaconUuid: ibeacon?.uuid ?? '',
      ibeaconMajor: ibeacon?.major ?? 0,
      ibeaconMinor: ibeacon?.minor ?? 0,
      measurePower: ibeacon?.measurePower ?? 0,
    );
  }
}

class _IbeaconFields {
  const _IbeaconFields({
    required this.uuid,
    required this.major,
    required this.minor,
    required this.measurePower,
  });

  final String uuid;
  final int major;
  final int minor;
  final int measurePower;
}
