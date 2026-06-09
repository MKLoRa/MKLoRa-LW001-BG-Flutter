import 'dart:convert';

import 'lw001_param_helpers.dart';

class Lw001PayloadConfig {
  const Lw001PayloadConfig({required this.confirmed, required this.retransIndex});

  final bool confirmed;
  final int retransIndex;

  static Lw001PayloadConfig fromBytes(List<int> data) {
    if (data.length < 2) {
      return const Lw001PayloadConfig(confirmed: false, retransIndex: 0);
    }
    return Lw001PayloadConfig(
      confirmed: data[0] == 1,
      retransIndex: (data[1] - 1).clamp(0, 3),
    );
  }

  List<int> toBytes() => [confirmed ? 1 : 0, retransIndex + 1];
}

class Lw001TimePoint {
  Lw001TimePoint({required this.hour, required this.minute});

  int hour;
  int minute;

  int toMinutes() => hour * 60 + minute;

  static Lw001TimePoint fromMinutes(int value) {
    final hour = value ~/ 60;
    final minute = value % 60;
    return Lw001TimePoint(hour: hour, minute: minute);
  }
}

class Lw001TimeSegment {
  Lw001TimeSegment({
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
    required this.reportInterval,
  });

  int startHour;
  int startMinute;
  int endHour;
  int endMinute;
  int reportInterval;

  List<int> encode() {
    final start = startHour * 60 + startMinute;
    final end = endHour * 60 + endMinute;
    return [
      ...Lw001ParamHelpers.uint16Bytes(start),
      ...Lw001ParamHelpers.uint16Bytes(end),
      ...Lw001ParamHelpers.int32Bytes(reportInterval),
    ];
  }
}

class Lw001ExportRecord {
  Lw001ExportRecord({required this.rawData, DateTime? time}) : time = time ?? DateTime.now();

  final DateTime time;
  final String rawData;
}

class Lw001StorageNotifyParseResult {
  const Lw001StorageNotifyParseResult({this.records, this.totalSum});

  final List<Lw001ExportRecord>? records;
  final int? totalSum;
}

class Lw001DataCodec {
  Lw001DataCodec._();

  /// Timing mode report points: one byte per point, 15-minute slots (native setTimePosReportPoints).
  static List<int> encodeTimePoints(List<Lw001TimePoint> points) {
    final bytes = <int>[];
    for (final point in points) {
      if (point.hour == 0 && point.minute == 0) {
        bytes.add(96);
      } else {
        bytes.add((point.hour * 60 + point.minute) ~/ 15);
      }
    }
    return bytes;
  }

  static List<Lw001TimePoint> decodeTimePoints(List<int> data) {
    final points = <Lw001TimePoint>[];
    for (final slot in data) {
      final totalMinutes = (slot & 0xFF) * 15;
      var hour = totalMinutes ~/ 60;
      final minute = totalMinutes % 60;
      if (hour == 24) {
        hour = 0;
      }
      points.add(Lw001TimePoint(hour: hour, minute: minute));
    }
    return points;
  }

  static List<int> encodeTimeSegments(List<Lw001TimeSegment> segments) {
    final bytes = <int>[];
    for (final segment in segments) {
      bytes.addAll(segment.encode());
    }
    return bytes;
  }

  static List<Lw001TimeSegment> decodeTimeSegments(List<int> data) {
    final segments = <Lw001TimeSegment>[];
    for (var i = 0; i + 7 < data.length; i += 8) {
      final start = Lw001ParamHelpers.uint16(data.sublist(i, i + 2));
      final end = Lw001ParamHelpers.uint16(data.sublist(i + 2, i + 4));
      final interval = Lw001ParamHelpers.int32(data.sublist(i + 4, i + 8));
      final startPoint = Lw001TimePoint.fromMinutes(start);
      final endPoint = Lw001TimePoint.fromMinutes(end);
      segments.add(
        Lw001TimeSegment(
          startHour: startPoint.hour,
          startMinute: startPoint.minute,
          endHour: endPoint.hour,
          endMinute: endPoint.minute,
          reportInterval: interval,
        ),
      );
    }
    return segments;
  }

  static List<String> decodeMacRules(List<int> data) {
    final rules = <String>[];
    var index = 0;
    while (index < data.length) {
      final length = data[index];
      index++;
      if (index + length > data.length) break;
      rules.add(Lw001ParamHelpers.bytesToHex(data.sublist(index, index + length)));
      index += length;
    }
    return rules;
  }

  static List<int> encodeMacRules(List<String> macs) {
    final bytes = <int>[];
    for (final mac in macs) {
      final macBytes = Lw001ParamHelpers.hexToBytes(mac);
      if (macBytes.isEmpty) continue;
      bytes.add(macBytes.length);
      bytes.addAll(macBytes);
    }
    return bytes;
  }

  static List<String> decodeNameRules(List<int> data) {
    final rules = <String>[];
    var index = 0;
    while (index < data.length) {
      final length = data[index];
      index++;
      if (index + length > data.length) break;
      rules.add(String.fromCharCodes(data.sublist(index, index + length)));
      index += length;
    }
    return rules;
  }

  static List<int> encodeNameRules(List<String> names) {
    final bytes = <int>[];
    for (final name in names) {
      final nameBytes = name.codeUnits;
      if (nameBytes.isEmpty) continue;
      bytes.add(nameBytes.length);
      bytes.addAll(nameBytes);
    }
    return bytes;
  }

  /// LW001-BG indicator bitmask (2 bytes), aligned with native IndicatorSettingsActivity.
  static int encodeIndicator({
    required bool tamper,
    required bool lowPower,
    required bool bleFix,
    required bool bleFixSuccess,
    required bool bleFixFail,
    required bool gpsFix,
    required bool gpsFixSuccess,
    required bool gpsFixFail,
    required bool wifiFix,
    required bool wifiFixSuccess,
    required bool wifiFixFail,
  }) =>
      (tamper ? 1 : 0) |
      (lowPower ? 2 : 0) |
      (bleFix ? 4 : 0) |
      (bleFixSuccess ? 8 : 0) |
      (bleFixFail ? 16 : 0) |
      (gpsFix ? 32 : 0) |
      (gpsFixSuccess ? 64 : 0) |
      (gpsFixFail ? 128 : 0) |
      (wifiFix ? 256 : 0) |
      (wifiFixSuccess ? 512 : 0) |
      (wifiFixFail ? 1024 : 0);

  static Map<String, bool> decodeIndicator(int value) {
    return {
      'tamper': (value & 1) == 1,
      'lowPower': (value & 2) == 2,
      'bleFix': (value & 4) == 4,
      'bleFixSuccess': (value & 8) == 8,
      'bleFixFail': (value & 16) == 16,
      'gpsFix': (value & 32) == 32,
      'gpsFixSuccess': (value & 64) == 64,
      'gpsFixFail': (value & 128) == 128,
      'wifiFix': (value & 256) == 256,
      'wifiFixSuccess': (value & 512) == 512,
      'wifiFixFail': (value & 1024) == 1024,
    };
  }

  static List<int> encodeIndicatorBytes({
    required bool tamper,
    required bool lowPower,
    required bool bleFix,
    required bool bleFixSuccess,
    required bool bleFixFail,
    required bool gpsFix,
    required bool gpsFixSuccess,
    required bool gpsFixFail,
    required bool wifiFix,
    required bool wifiFixSuccess,
    required bool wifiFixFail,
  }) {
    final value = encodeIndicator(
      tamper: tamper,
      lowPower: lowPower,
      bleFix: bleFix,
      bleFixSuccess: bleFixSuccess,
      bleFixFail: bleFixFail,
      gpsFix: gpsFix,
      gpsFixSuccess: gpsFixSuccess,
      gpsFixFail: gpsFixFail,
      wifiFix: wifiFix,
      wifiFixSuccess: wifiFixSuccess,
      wifiFixFail: wifiFixFail,
    );
    return [(value >> 8) & 0xFF, value & 0xFF];
  }

  static Map<String, bool> decodeSelftestStatus(int value) {
    return {
      'ok': value == 0,
      'flashFail': (value & 0x01) == 0x01,
      'axisFail': (value & 0x02) == 0x02,
      'wifiFail': (value & 0x04) == 0x04,
      'gpsFail': (value & 0x08) == 0x08,
    };
  }

  static Map<String, int>? decodeBatteryInfo(List<int> data) {
    if (data.length < 36) {
      return null;
    }
    int readField(int offset) =>
        Lw001ParamHelpers.bytesToInt(data.sublist(offset, offset + 4));
    return {
      'runtime': readField(0),
      'advTimes': readField(4),
      'flashTimes': readField(8),
      'axisDuration': readField(12),
      'bleFixDuration': readField(16),
      'wifiFixDuration': readField(20),
      'gpsFixDuration': readField(24),
      'loraTransmissionTimes': readField(28),
      'loraPower': readField(32),
    };
  }

  /// LW001-BG battery consume block (44-byte payload, native BatteryConsumeActivity).
  static Map<String, dynamic>? decodeBatteryConsumeInfo(List<int> data) {
    if (data.length < 44) {
      return null;
    }
    int readField(int offset) =>
        Lw001ParamHelpers.bytesToInt(data.sublist(offset, offset + 4));
    final consumeRaw = readField(32);
    return {
      'runtime': readField(0),
      'advTimes': readField(4),
      'axisDuration': readField(8),
      'bleFixDuration': readField(12),
      'wifiFixDuration': readField(16),
      'gpsFixDuration': readField(20),
      'loraTransmissionTimes': readField(24),
      'loraPower': readField(28),
      'batteryConsumeMah': consumeRaw * 0.001,
      'staticPosPayload': readField(36),
      'motionPosPayload': readField(40),
    };
  }

  static String formatBatteryConsumeMah(double value) {
    return value.toStringAsFixed(3).replaceAll(RegExp(r'\.?0+$'), '');
  }

  static Lw001StorageNotifyParseResult? parseStorageNotify(List<int> value) {
    if (value.length < 5 || value[0] != 0xED || value[1] != 0x02) {
      return null;
    }
    final cmd = value[2] & 0xFF;
    if (cmd != 0x01) {
      return null;
    }
    final dataCount = value[4] & 0xFF;
    if (dataCount > 0) {
      final notifyTime = DateTime.now();
      final records = <Lw001ExportRecord>[];
      var index = 5;
      while (index < value.length) {
        final dataLength = value[index] & 0xFF;
        index++;
        var rawData = '';
        if (dataLength > 0 && index + dataLength <= value.length) {
          rawData = Lw001ParamHelpers.bytesToHex(
            value.sublist(index, index + dataLength),
          );
          index += dataLength;
        }
        records.add(Lw001ExportRecord(rawData: rawData, time: notifyTime));
      }
      return Lw001StorageNotifyParseResult(records: records);
    }
    if (value.length > 5) {
      var sum = 0;
      for (var i = 5; i < value.length; i++) {
        sum = (sum << 8) | (value[i] & 0xFF);
      }
      return Lw001StorageNotifyParseResult(totalSum: sum);
    }
    return null;
  }

  static List<int> encodeLoraUplinkStrategy({
    required bool adr,
    required int dr1,
    required int dr2,
  }) =>
      [adr ? 1 : 0, 1, dr1, dr2];

  static List<int> encodeAccCondition(int threshold, int duration) => [threshold, duration];
}

class Lw001FilterStringSetting {
  const Lw001FilterStringSetting({
    this.enabled = false,
    this.whitelist = false,
    this.value = '',
  });

  final bool enabled;
  final bool whitelist;
  final String value;
}

class Lw001FilterRangeSetting {
  const Lw001FilterRangeSetting({
    this.enabled = false,
    this.whitelist = false,
    this.min = 0,
    this.max = 0,
  });

  final bool enabled;
  final bool whitelist;
  final int min;
  final int max;
}

class Lw001RawDataFilterRule {
  Lw001RawDataFilterRule({
    this.dataTypeHex = '',
    this.min = 0,
    this.max = 0,
    this.rawDataHex = '',
  });

  String dataTypeHex;
  int min;
  int max;
  String rawDataHex;
}

class Lw001FilterPayloadCodec {
  Lw001FilterPayloadCodec._();

  static Lw001FilterStringSetting parseStringPayload(List<int> data) {
    if (data.isEmpty || (data[0] & 0xFF) == 0) {
      return const Lw001FilterStringSetting();
    }
    final flag = data[0] & 0xFF;
    return Lw001FilterStringSetting(
      enabled: true,
      whitelist: flag > 1,
      value: data.length > 1 ? String.fromCharCodes(data.sublist(1)) : '',
    );
  }

  static Lw001FilterStringSetting parseHexPayload(List<int> data) {
    if (data.isEmpty || (data[0] & 0xFF) == 0) {
      return const Lw001FilterStringSetting();
    }
    final flag = data[0] & 0xFF;
    return Lw001FilterStringSetting(
      enabled: true,
      whitelist: flag > 1,
      value: data.length > 1 ? Lw001ParamHelpers.bytesToHex(data.sublist(1)) : '',
    );
  }

  static List<int> encodeStringPayload({
    required bool enabled,
    required bool whitelist,
    required String value,
    required bool hex,
  }) {
    if (!enabled || value.isEmpty) {
      return const [0];
    }
    final bytes = hex ? Lw001ParamHelpers.hexToBytes(value) : utf8.encode(value);
    return [whitelist ? 2 : 1, ...bytes];
  }

  static Lw001FilterRangeSetting parseRangePayload(List<int> data) {
    if (data.isEmpty || (data[0] & 0xFF) == 0) {
      return const Lw001FilterRangeSetting();
    }
    final flag = data[0] & 0xFF;
    return Lw001FilterRangeSetting(
      enabled: true,
      whitelist: flag > 1,
      min: data.length > 2 ? Lw001ParamHelpers.uint16(data.sublist(1, 3)) : 0,
      max: data.length > 4 ? Lw001ParamHelpers.uint16(data.sublist(3, 5)) : 0,
    );
  }

  static List<int> encodeRangePayload({
    required bool enabled,
    required bool whitelist,
    required int min,
    required int max,
  }) {
    if (!enabled) {
      return const [0];
    }
    return [
      whitelist ? 2 : 1,
      ...Lw001ParamHelpers.uint16Bytes(min),
      ...Lw001ParamHelpers.uint16Bytes(max),
    ];
  }

  static List<Lw001RawDataFilterRule> parseRawDataRules(List<int> data) {
    if (data.isEmpty || (data[0] & 0xFF) == 0) {
      return [];
    }
    final rules = <Lw001RawDataFilterRule>[];
    var index = 1;
    while (index < data.length) {
      final filterLength = data[index] & 0xFF;
      index++;
      if (index >= data.length) break;
      final dataType = data[index] & 0xFF;
      index++;
      if (index >= data.length) break;
      final min = data[index] & 0xFF;
      index++;
      if (index >= data.length) break;
      final max = data[index] & 0xFF;
      index++;
      final payloadLength = filterLength - 3;
      var rawData = '';
      if (payloadLength > 0 && index + payloadLength <= data.length) {
        rawData = Lw001ParamHelpers.bytesToHex(data.sublist(index, index + payloadLength));
        index += payloadLength;
      }
      rules.add(
        Lw001RawDataFilterRule(
          dataTypeHex: dataType.toRadixString(16).padLeft(2, '0').toUpperCase(),
          min: min,
          max: max,
          rawDataHex: rawData,
        ),
      );
    }
    return rules;
  }

  static bool rawDataWhitelistFromPayload(List<int> data) =>
      data.isNotEmpty && (data[0] & 0xFF) > 1;

  static bool rawDataEnabledFromPayload(List<int> data) =>
      data.isNotEmpty && (data[0] & 0xFF) != 0;

  static List<int> encodeRawDataPayload({
    required bool enabled,
    required bool whitelist,
    required List<Lw001RawDataFilterRule> rules,
  }) {
    if (!enabled || rules.isEmpty) {
      return const [0];
    }
    final body = <int>[whitelist ? 2 : 1];
    for (final rule in rules) {
      final rawBytes = Lw001ParamHelpers.hexToBytes(rule.rawDataHex);
      final dataType = int.tryParse(rule.dataTypeHex, radix: 16) ?? 0;
      final filterLength = 3 + rawBytes.length;
      body
        ..add(filterLength & 0xFF)
        ..add(dataType & 0xFF)
        ..add(rule.min & 0xFF)
        ..add(rule.max & 0xFF)
        ..addAll(rawBytes);
    }
    return body;
  }

  static bool validateRawDataRules(List<Lw001RawDataFilterRule> rules) {
    if (rules.isEmpty) {
      return false;
    }
    for (final rule in rules) {
      final dataTypeStr = rule.dataTypeHex.trim();
      if (dataTypeStr.isEmpty) {
        return false;
      }
      final dataType = int.tryParse(dataTypeStr, radix: 16);
      if (dataType == null) {
        return false;
      }
      final rawData = rule.rawDataHex.trim();
      if (rawData.isEmpty || rawData.length.isOdd) {
        return false;
      }
      final min = rule.min;
      final max = rule.max;
      if (min == 0 && max != 0) {
        return false;
      }
      if (min > 62 || max > 62 || max < min) {
        return false;
      }
      if (min > 0) {
        final interval = max - min;
        if (rawData.length != (interval + 1) * 2) {
          return false;
        }
      }
    }
    return true;
  }
}
