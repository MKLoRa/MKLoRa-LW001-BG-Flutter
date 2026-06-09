import 'lw001_data_codec.dart';
import 'lw001_param_helpers.dart';
import 'lw001_param_key.dart';
import 'lw001_protocol_api.dart';

enum Lw001FilterConditionSlot { a, b }

class Lw001FilterConditionApi {
  Lw001FilterConditionApi(this._api);

  final Lw001ProtocolApi _api;

  static String label(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a ? 'A' : 'B';

  static String title(Lw001FilterConditionSlot slot) =>
      'Filter Condition ${label(slot)}';

  Lw001ParamKey _switchKey(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a
          ? Lw001ParamKey.filterSwitchA
          : Lw001ParamKey.filterSwitchB;

  Lw001ParamKey _rssiKey(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a
          ? Lw001ParamKey.filterRssiA
          : Lw001ParamKey.filterRssiB;

  Lw001ParamKey _macKey(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a
          ? Lw001ParamKey.filterMacA
          : Lw001ParamKey.filterMacB;

  Lw001ParamKey _advNameKey(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a
          ? Lw001ParamKey.filterAdvNameA
          : Lw001ParamKey.filterAdvNameB;

  Lw001ParamKey _uuidKey(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a
          ? Lw001ParamKey.filterUuidA
          : Lw001ParamKey.filterUuidB;

  Lw001ParamKey _majorKey(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a
          ? Lw001ParamKey.filterMajorRangeA
          : Lw001ParamKey.filterMajorRangeB;

  Lw001ParamKey _minorKey(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a
          ? Lw001ParamKey.filterMinorRangeA
          : Lw001ParamKey.filterMinorRangeB;

  Lw001ParamKey _rawDataKey(Lw001FilterConditionSlot slot) =>
      slot == Lw001FilterConditionSlot.a
          ? Lw001ParamKey.filterRawDataA
          : Lw001ParamKey.filterRawDataB;

  Future<bool> readSwitch(Lw001FilterConditionSlot slot) async {
    final result = await _api.readParam(_switchKey(slot));
    return Lw001ParamHelpers.uint8(result.data) == 1;
  }

  Future<int> readRssi(Lw001FilterConditionSlot slot) async {
    final result = await _api.readParam(_rssiKey(slot));
    return Lw001ParamHelpers.byte0(result.data, defaultValue: -127);
  }

  Future<Lw001FilterStringSetting> readMac(Lw001FilterConditionSlot slot) async {
    final result = await _api.readParam(_macKey(slot));
    return Lw001FilterPayloadCodec.parseHexPayload(result.data);
  }

  Future<Lw001FilterStringSetting> readAdvName(Lw001FilterConditionSlot slot) async {
    final result = await _api.readParam(_advNameKey(slot));
    return Lw001FilterPayloadCodec.parseStringPayload(result.data);
  }

  Future<Lw001FilterStringSetting> readUuid(Lw001FilterConditionSlot slot) async {
    final result = await _api.readParam(_uuidKey(slot));
    return Lw001FilterPayloadCodec.parseHexPayload(result.data);
  }

  Future<Lw001FilterRangeSetting> readMajor(Lw001FilterConditionSlot slot) async {
    final result = await _api.readParam(_majorKey(slot));
    return Lw001FilterPayloadCodec.parseRangePayload(result.data);
  }

  Future<Lw001FilterRangeSetting> readMinor(Lw001FilterConditionSlot slot) async {
    final result = await _api.readParam(_minorKey(slot));
    return Lw001FilterPayloadCodec.parseRangePayload(result.data);
  }

  Future<({bool enabled, bool whitelist, List<Lw001RawDataFilterRule> rules})> readRawData(
    Lw001FilterConditionSlot slot,
  ) async {
    final result = await _api.readParam(_rawDataKey(slot));
    return (
      enabled: Lw001FilterPayloadCodec.rawDataEnabledFromPayload(result.data),
      whitelist: Lw001FilterPayloadCodec.rawDataWhitelistFromPayload(result.data),
      rules: Lw001FilterPayloadCodec.parseRawDataRules(result.data),
    );
  }

  Future<bool> writeSwitch(Lw001FilterConditionSlot slot, bool enabled) =>
      _api.writeParam(_switchKey(slot), [enabled ? 1 : 0]);

  Future<bool> writeRssi(Lw001FilterConditionSlot slot, int rssi) =>
      _api.writeParam(_rssiKey(slot), [rssi & 0xFF]);

  Future<bool> writeMac(
    Lw001FilterConditionSlot slot, {
    required bool enabled,
    required bool whitelist,
    required String mac,
  }) =>
      _api.writeParam(
        _macKey(slot),
        Lw001FilterPayloadCodec.encodeStringPayload(
          enabled: enabled,
          whitelist: whitelist,
          value: mac,
          hex: true,
        ),
      );

  Future<bool> writeAdvName(
    Lw001FilterConditionSlot slot, {
    required bool enabled,
    required bool whitelist,
    required String name,
  }) =>
      _api.writeParam(
        _advNameKey(slot),
        Lw001FilterPayloadCodec.encodeStringPayload(
          enabled: enabled,
          whitelist: whitelist,
          value: name,
          hex: false,
        ),
      );

  Future<bool> writeUuid(
    Lw001FilterConditionSlot slot, {
    required bool enabled,
    required bool whitelist,
    required String uuid,
  }) =>
      _api.writeParam(
        _uuidKey(slot),
        Lw001FilterPayloadCodec.encodeStringPayload(
          enabled: enabled,
          whitelist: whitelist,
          value: uuid,
          hex: true,
        ),
      );

  Future<bool> writeMajor(
    Lw001FilterConditionSlot slot, {
    required bool enabled,
    required bool whitelist,
    required int min,
    required int max,
  }) =>
      _api.writeParam(
        _majorKey(slot),
        Lw001FilterPayloadCodec.encodeRangePayload(
          enabled: enabled,
          whitelist: whitelist,
          min: min,
          max: max,
        ),
      );

  Future<bool> writeMinor(
    Lw001FilterConditionSlot slot, {
    required bool enabled,
    required bool whitelist,
    required int min,
    required int max,
  }) =>
      _api.writeParam(
        _minorKey(slot),
        Lw001FilterPayloadCodec.encodeRangePayload(
          enabled: enabled,
          whitelist: whitelist,
          min: min,
          max: max,
        ),
      );

  Future<bool> writeRawData(
    Lw001FilterConditionSlot slot, {
    required bool enabled,
    required bool whitelist,
    required List<Lw001RawDataFilterRule> rules,
  }) =>
      _api.writeParam(
        _rawDataKey(slot),
        Lw001FilterPayloadCodec.encodeRawDataPayload(
          enabled: enabled,
          whitelist: whitelist,
          rules: rules,
        ),
      );
}
