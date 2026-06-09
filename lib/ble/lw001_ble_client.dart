import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'lw001_constants.dart';
import 'lw001_data_codec.dart';
import 'lw001_disconnect_event.dart';
import 'lw001_protocol_codec.dart';
import 'lw001_protocol_logger.dart';

class Lw001BleClient {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _passwordChar;
  BluetoothCharacteristic? _disconnectChar;
  BluetoothCharacteristic? _paramsChar;
  BluetoothCharacteristic? _storageDataNotifyChar;
  BluetoothCharacteristic? _logNotifyChar;
  BluetoothCharacteristic? _modelNumberChar;
  BluetoothCharacteristic? _serialNumberChar;
  BluetoothCharacteristic? _firmwareRevisionChar;
  BluetoothCharacteristic? _hardwareRevisionChar;
  BluetoothCharacteristic? _softwareRevisionChar;
  BluetoothCharacteristic? _manufacturerNameChar;

  final Map<String, StreamSubscription<List<int>>> _notifySubscriptions = {};
  final Map<String, Completer<List<int>>> _pendingRequests = {};
  final Map<String, List<List<int>>> _packetBuffers = {};
  final _disconnectController = StreamController<Lw001DisconnectEvent>.broadcast();
  final _storageNotifyController =
      StreamController<Lw001StorageNotifyParseResult>.broadcast();
  final _logNotifyController = StreamController<String>.broadcast();
  var _logNotifySubscribed = false;
  var _connectionClosed = false;
  StreamSubscription<BluetoothConnectionState>? _connectionStateSubscription;
  Future<void> _requestChain = Future<void>.value();

  Stream<Lw001DisconnectEvent> get disconnectEvents => _disconnectController.stream;

  Stream<Lw001StorageNotifyParseResult> get storageNotifyEvents =>
      _storageNotifyController.stream;

  Stream<String> get logNotifyEvents => _logNotifyController.stream;

  bool get isLogNotifyEnabled => _logNotifySubscribed;

  BluetoothDevice? get device => _device;
  bool get isConnected => _device?.isConnected ?? false;

  Future<void> connectWithRetry(BluetoothDevice device) async {
    _connectionClosed = false;
    _device = device;
    final deadline = DateTime.now().add(Lw001ProtocolConstants.connectTotalTimeout);
    Object? lastError;

    for (var attempt = 0; attempt < Lw001ProtocolConstants.connectMaxAttempts; attempt++) {
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        throw TimeoutException(
          'Connection timed out after ${Lw001ProtocolConstants.connectTotalTimeout.inSeconds}s',
        );
      }

      try {
        if (device.isConnected) {
          await device.disconnect();
        }
        await device.connect(
          timeout: remaining,
          autoConnect: false,
        );
        if (Platform.isAndroid) {
          await device.requestMtu(247);
        }
        await _discoverServices(device);
        await _enableNotifications();
        await Future<void>.delayed(const Duration(milliseconds: 500));
        _listenConnectionState(device);
        return;
      } catch (error) {
        lastError = error;
        debugPrint('LW001 connect attempt ${attempt + 1} failed: $error');
        if (attempt < Lw001ProtocolConstants.connectMaxAttempts - 1) {
          await Future<void>.delayed(
            const Duration(milliseconds: Lw001ProtocolConstants.connectRetryDelayMs),
          );
        }
      }
    }

    throw lastError ?? Exception('Connection failed');
  }

  Future<void> disconnect() async {
    _markConnectionClosed();
    await disableLogNotify();
    await _clearSubscriptions();
    final device = _device;
    _device = null;
    if (device != null && device.isConnected) {
      await device.disconnect();
    }
  }

  Future<bool> verifyPassword(String password) async {
    final characteristic = _requireCharacteristic(_passwordChar, 'password');
    final response = await _sendFrame(
      characteristic: characteristic,
      payload: Lw001ProtocolCodec.buildPasswordFrame(password),
      key: Lw001ProtocolConstants.passwordCmd,
      matcher: Lw001ProtocolCodec.isPasswordSuccess,
    );
    return Lw001ProtocolCodec.isPasswordSuccess(response);
  }

  Future<Lw001ParamResult> readParam({
    required int key,
    Lw001ParamChannel channel = Lw001ParamChannel.runtime,
    bool packet = false,
  }) async {
    final characteristic = _characteristicForChannel(channel);
    final response = await _sendFrame(
      characteristic: characteristic,
      payload: Lw001ProtocolCodec.buildReadFrame(key: key, packet: packet),
      key: key,
    );
    final parsed = Lw001ProtocolCodec.parseReadResponse(response);
    if (parsed == null) {
      throw Lw001ProtocolException(
        'Invalid read response for 0x${key.toRadixString(16)}',
      );
    }
    return Lw001ParamResult(
      key: parsed.key,
      data: parsed.data,
      raw: response,
    );
  }

  Future<bool> writeParam({
    required int key,
    required List<int> data,
    Lw001ParamChannel channel = Lw001ParamChannel.runtime,
    bool packet = false,
    int packetCount = 1,
    int packetIndex = 0,
  }) async {
    final characteristic = _characteristicForChannel(channel);
    final response = await _sendFrame(
      characteristic: characteristic,
      payload: Lw001ProtocolCodec.buildWriteFrame(
        key: key,
        data: data,
        packet: packet,
        packetCount: packetCount,
        packetIndex: packetIndex,
      ),
      key: key,
      matcher: (value) => Lw001ProtocolCodec.isWriteAck(value, key),
    );
    return Lw001ProtocolCodec.isWriteSuccess(response, key);
  }

  Future<String> readDeviceInfoString(
    BluetoothCharacteristic characteristic, {
    required String name,
  }) async {
    final value = await characteristic.read();
    Lw001ProtocolLogger.logGattRead(name: name, value: value);
    return String.fromCharCodes(value.where((b) => b != 0)).trim();
  }

  Future<String> readModelNumber() => readDeviceInfoString(
        _requireCharacteristic(_modelNumberChar, 'model number'),
        name: 'modelNumber',
      );
  Future<String> readSerialNumber() => readDeviceInfoString(
        _requireCharacteristic(_serialNumberChar, 'serial number'),
        name: 'serialNumber',
      );
  Future<String> readFirmwareRevision() => readDeviceInfoString(
        _requireCharacteristic(_firmwareRevisionChar, 'firmware revision'),
        name: 'firmwareRevision',
      );
  Future<String> readHardwareRevision() => readDeviceInfoString(
        _requireCharacteristic(_hardwareRevisionChar, 'hardware revision'),
        name: 'hardwareRevision',
      );
  Future<String> readSoftwareRevision() => readDeviceInfoString(
        _requireCharacteristic(_softwareRevisionChar, 'software revision'),
        name: 'softwareRevision',
      );
  Future<String> readManufacturerName() => readDeviceInfoString(
        _requireCharacteristic(_manufacturerNameChar, 'manufacturer name'),
        name: 'manufacturerName',
      );

  Future<void> enableLogNotify() async {
    final characteristic = _logNotifyChar;
    if (characteristic == null) {
      throw Lw001ProtocolException('Log notify characteristic unavailable');
    }
    if (_logNotifySubscribed) {
      return;
    }
    await characteristic.setNotifyValue(true);
    await _notifySubscriptions['log']?.cancel();
    _notifySubscriptions['log'] = characteristic.onValueReceived.listen(
      (value) => _handleNotification('log', value),
    );
    _logNotifySubscribed = true;
  }

  Future<void> disableLogNotify() async {
    final characteristic = _logNotifyChar;
    if (characteristic == null || !_logNotifySubscribed) {
      return;
    }
    await _notifySubscriptions['log']?.cancel();
    _notifySubscriptions.remove('log');
    try {
      await characteristic.setNotifyValue(false);
    } on FlutterBluePlusException {
      // Device may already be disconnected during teardown.
    }
    _logNotifySubscribed = false;
  }

  Future<void> _discoverServices(BluetoothDevice device) async {
    final services = await device.discoverServices();
    final deviceInfo = _findService(services, Lw001Uuids.deviceInfoService);
    final custom = _findService(services, Lw001Uuids.customService);

    if (deviceInfo == null) {
      throw Lw001ProtocolException('Device Information Service not found');
    }
    if (custom == null) {
      throw Lw001ProtocolException('Custom service 0xAA00 not found');
    }

    _modelNumberChar = _findCharacteristic(deviceInfo, Lw001Uuids.modelNumber);
    _serialNumberChar = _findCharacteristic(deviceInfo, Lw001Uuids.serialNumber);
    _firmwareRevisionChar = _findCharacteristic(deviceInfo, Lw001Uuids.firmwareRevision);
    _hardwareRevisionChar = _findCharacteristic(deviceInfo, Lw001Uuids.hardwareRevision);
    _softwareRevisionChar = _findCharacteristic(deviceInfo, Lw001Uuids.softwareRevision);
    _manufacturerNameChar = _findCharacteristic(deviceInfo, Lw001Uuids.manufacturerName);

    _passwordChar = _findCharacteristic(custom, Lw001Uuids.password);
    _disconnectChar = _findCharacteristic(custom, Lw001Uuids.disconnectNotify);
    _paramsChar = _findCharacteristic(custom, Lw001Uuids.params);
    _storageDataNotifyChar = _findCharacteristic(custom, Lw001Uuids.storageDataNotify);
    _logNotifyChar = _findCharacteristic(custom, Lw001Uuids.logNotify);

    if (_passwordChar == null || _paramsChar == null || _disconnectChar == null) {
      throw Lw001ProtocolException('Required custom characteristics not found');
    }
  }

  Future<void> _enableNotifications() async {
    await _subscribeCharacteristic(_passwordChar!, 'password');
    await _subscribeCharacteristic(_disconnectChar!, 'disconnect');
    await _subscribeCharacteristic(_paramsChar!, 'params');
    if (_storageDataNotifyChar != null) {
      await _subscribeCharacteristic(_storageDataNotifyChar!, 'storageData');
    }
  }

  Future<void> _subscribeCharacteristic(
    BluetoothCharacteristic characteristic,
    String channelKey,
  ) async {
    await characteristic.setNotifyValue(true);
    await _notifySubscriptions[channelKey]?.cancel();
    _notifySubscriptions[channelKey] = characteristic.onValueReceived.listen(
      (value) => _handleNotification(channelKey, value),
    );
  }

  void _handleNotification(String channelKey, List<int> value) {
    if (value.isEmpty) {
      return;
    }

    if (channelKey == 'disconnect') {
      Lw001ProtocolLogger.logDisconnectNotify(value);
      final event = Lw001DisconnectEvent.fromNotificationBytes(value);
      if (event != null) {
        _markConnectionClosed();
        _disconnectController.add(event);
      }
      return;
    }

    if (channelKey == 'storageData') {
      Lw001ProtocolLogger.logRx(channel: channelKey, payload: value);
      final parsed = Lw001DataCodec.parseStorageNotify(value);
      if (parsed != null) {
        _storageNotifyController.add(parsed);
      }
      return;
    }

    if (channelKey == 'log') {
      Lw001ProtocolLogger.logRx(channel: channelKey, payload: value);
      if (value.isNotEmpty) {
        _logNotifyController.add(String.fromCharCodes(value));
      }
      return;
    }

    if (value[0] == Lw001ProtocolConstants.headPacket) {
      Lw001ProtocolLogger.logRx(channel: channelKey, payload: value, partialPacket: true);
      final requestKey = _requestKeyFromPacket(value);
      _packetBuffers.putIfAbsent(requestKey, () => []).add(value);
      final packets = _packetBuffers[requestKey]!;
      final expectedCount = value[3];
      if (packets.length >= expectedCount) {
        final merged = Lw001ProtocolCodec.reassemblePacketResponses(packets);
        _packetBuffers.remove(requestKey);
        Lw001ProtocolLogger.logRx(channel: channelKey, payload: merged);
        _completeRequest(requestKey, merged);
      }
      return;
    }

    Lw001ProtocolLogger.logRx(channel: channelKey, payload: value);
    final requestKey = _requestKeyFromFrame(value);
    _completeRequest(requestKey, value);
  }

  Future<List<int>> _sendFrame({
    required BluetoothCharacteristic characteristic,
    required List<int> payload,
    required int key,
    bool Function(List<int> value)? matcher,
  }) {
    return _enqueueRequest(() async {
      final requestKey = _requestKey(key);
      final completer = Completer<List<int>>();
      _pendingRequests[requestKey] = completer;

      try {
        Lw001ProtocolLogger.logTx(
          channel: _channelNameForCharacteristic(characteristic),
          key: key,
          payload: payload,
        );
        final withoutResponse = _shouldWriteWithoutResponse(characteristic);
        try {
          await characteristic.write(payload, withoutResponse: withoutResponse);
        } on FlutterBluePlusException catch (error) {
          _markConnectionClosed();
          throw Lw001ProtocolException(_connectionErrorMessage(error));
        }
        final response = await completer.future.timeout(
          Lw001ProtocolConstants.requestTimeout,
          onTimeout: () {
            Lw001ProtocolLogger.logError('Request timeout for $requestKey');
            throw Lw001ProtocolTimeoutException(requestKey);
          },
        );
        if (matcher != null && !matcher(response)) {
          Lw001ProtocolLogger.logError('Unexpected response for $requestKey');
          throw Lw001ProtocolException('Unexpected response for $requestKey');
        }
        return response;
      } finally {
        _pendingRequests.remove(requestKey);
        _packetBuffers.remove(requestKey);
      }
    });
  }

  Future<T> _enqueueRequest<T>(Future<T> Function() action) {
    final task = _requestChain.then((_) async {
      _ensureConnected();
      try {
        return await action();
      } on FlutterBluePlusException catch (error) {
        _markConnectionClosed();
        throw Lw001ProtocolException(_connectionErrorMessage(error));
      }
    });
    _requestChain = task.then((_) {}, onError: (_) {});
    return task;
  }

  void _ensureConnected() {
    if (_connectionClosed || !isConnected) {
      throw Lw001ProtocolException.connectionClosed();
    }
  }

  void _markConnectionClosed() {
    if (_connectionClosed) {
      return;
    }
    _connectionClosed = true;
    for (final completer in _pendingRequests.values) {
      if (!completer.isCompleted) {
        completer.completeError(Lw001ProtocolException.connectionClosed());
      }
    }
    _pendingRequests.clear();
    _packetBuffers.clear();
  }

  String _connectionErrorMessage(FlutterBluePlusException error) {
    if (error.code == 6 || error.toString().contains('not connected')) {
      return Lw001ProtocolException.connectionClosedMessage;
    }
    return error.toString();
  }

  bool _shouldWriteWithoutResponse(BluetoothCharacteristic characteristic) {
    final properties = characteristic.properties;
    if (properties.write) {
      return false;
    }
    return properties.writeWithoutResponse;
  }

  void _completeRequest(String requestKey, List<int> value) {
    final completer = _pendingRequests[requestKey];
    if (completer != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }

  BluetoothCharacteristic _characteristicForChannel(Lw001ParamChannel channel) {
    switch (channel) {
      case Lw001ParamChannel.runtime:
        return _requireCharacteristic(_paramsChar, 'params');
      case Lw001ParamChannel.storageData:
        return _requireCharacteristic(_storageDataNotifyChar, 'storage data');
    }
  }

  BluetoothService? _findService(List<BluetoothService> services, String uuid) {
    final target = Guid(uuid);
    for (final service in services) {
      if (service.uuid == target) {
        return service;
      }
    }
    return null;
  }

  BluetoothCharacteristic? _findCharacteristic(
    BluetoothService service,
    String uuid,
  ) {
    final target = Guid(uuid);
    for (final characteristic in service.characteristics) {
      if (characteristic.uuid == target) {
        return characteristic;
      }
    }
    return null;
  }

  BluetoothCharacteristic _requireCharacteristic(
    BluetoothCharacteristic? characteristic,
    String name,
  ) {
    if (characteristic == null) {
      throw Lw001ProtocolException('$name characteristic unavailable');
    }
    return characteristic;
  }

  String _channelNameForCharacteristic(BluetoothCharacteristic characteristic) {
    if (identical(characteristic, _passwordChar)) return 'password';
    if (identical(characteristic, _paramsChar)) return 'params';
    if (identical(characteristic, _storageDataNotifyChar)) return 'storageData';
    if (identical(characteristic, _logNotifyChar)) return 'log';
    return characteristic.uuid.toString();
  }

  String _requestKey(int key) => key.toRadixString(16);

  String _requestKeyFromFrame(List<int> value) {
    if (value.length < 3) {
      return 'unknown';
    }
    return _requestKey(value[2] & 0xFF);
  }

  String _requestKeyFromPacket(List<int> value) {
    if (value.length < 3) {
      return 'unknown';
    }
    return _requestKey(value[2] & 0xFF);
  }

  void _listenConnectionState(BluetoothDevice device) {
    _connectionStateSubscription?.cancel();
    _connectionStateSubscription = device.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) {
        _markConnectionClosed();
        _disconnectController.add(Lw001DisconnectEvent.generic);
      }
    });
  }

  Future<void> _clearSubscriptions() async {
    await _connectionStateSubscription?.cancel();
    _connectionStateSubscription = null;
    for (final subscription in _notifySubscriptions.values) {
      await subscription.cancel();
    }
    _notifySubscriptions.clear();
  }
}

enum Lw001ParamChannel {
  runtime,
  storageData,
}

class Lw001ParamResult {
  const Lw001ParamResult({
    required this.key,
    required this.data,
    required this.raw,
  });

  final int key;
  final List<int> data;
  final List<int> raw;
}

class Lw001ProtocolException implements Exception {
  Lw001ProtocolException(this.message);

  static const connectionClosedMessage = 'Connection closed';

  factory Lw001ProtocolException.connectionClosed() =>
      Lw001ProtocolException(connectionClosedMessage);

  final String message;

  bool get isConnectionClosed => message == connectionClosedMessage;

  @override
  String toString() => 'Lw001ProtocolException: $message';
}

class Lw001ProtocolTimeoutException extends TimeoutException {
  Lw001ProtocolTimeoutException(String requestKey)
      : super(requestKey, Lw001ProtocolConstants.requestTimeout);

  static const userMessage = 'Failed';
}
