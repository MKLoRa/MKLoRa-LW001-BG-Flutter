import 'lw001_ble_client.dart';
import 'lw001_param_key.dart';

class Lw001ProtocolApi {
  Lw001ProtocolApi(this._client);

  final Lw001BleClient _client;

  Lw001BleClient get client => _client;

  Future<bool> verifyPassword(String password) {
    return _client.verifyPassword(password);
  }

  Future<Lw001ParamResult> readParam(
    Lw001ParamKey key, {
    Lw001ParamChannel channel = Lw001ParamChannel.runtime,
    bool packet = false,
  }) {
    if (!key.canRead) {
      throw Lw001ProtocolException('Parameter ${key.name} is write-only');
    }
    return _client.readParam(
      key: key.key,
      channel: channel,
      packet: packet,
    );
  }

  Future<bool> writeParam(
    Lw001ParamKey key,
    List<int> data, {
    Lw001ParamChannel channel = Lw001ParamChannel.runtime,
    bool packet = false,
    int packetCount = 1,
    int packetIndex = 0,
  }) {
    if (!key.canWrite) {
      throw Lw001ProtocolException('Parameter ${key.name} is read-only');
    }
    return _client.writeParam(
      key: key.key,
      data: data,
      channel: channel,
      packet: packet,
      packetCount: packetCount,
      packetIndex: packetIndex,
    );
  }
}

class Lw001DeviceInfoApi {
  Lw001DeviceInfoApi(this._client);

  final Lw001BleClient _client;

  Future<String> readModelNumber() => _client.readModelNumber();
  Future<String> readSerialNumber() => _client.readSerialNumber();
  Future<String> readFirmwareRevision() => _client.readFirmwareRevision();
  Future<String> readHardwareRevision() => _client.readHardwareRevision();
  Future<String> readSoftwareRevision() => _client.readSoftwareRevision();
  Future<String> readManufacturerName() => _client.readManufacturerName();
}
