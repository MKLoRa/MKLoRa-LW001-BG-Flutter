import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/bottom_picker_dialog.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class LoRaConnSettingPage extends StatefulWidget {
  const LoRaConnSettingPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<LoRaConnSettingPage> createState() => _LoRaConnSettingPageState();
}

class _LoRaConnSettingPageState extends State<LoRaConnSettingPage> {
  final _state = Lw001LoraConnState();
  final _devEui = TextEditingController();
  final _appEui = TextEditingController();
  final _appKey = TextEditingController();
  final _devAddr = TextEditingController();
  final _appSkey = TextEditingController();
  final _nwkSkey = TextEditingController();
  final _adrAckLimit = TextEditingController();
  final _adrAckDelay = TextEditingController();

  int _modeIndex = 1;
  int _selectedRegion = 5;
  int _messageTypeIndex = 0;
  int _maxRetransIndex = 0;
  bool _advanced = false;
  bool _adr = true;
  bool _dutyCycle = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final mode = await api.readLoraMode();
      final devEui = await api.readLoraDevEui();
      final appEui = await api.readLoraAppEui();
      final appKey = await api.readLoraAppKey();
      final devAddr = await api.readLoraDevAddr();
      final appSkey = await api.readLoraAppSkey();
      final nwkSkey = await api.readLoraNwkSkey();
      final regionResult = await api.readLoraRegion();
      final ch = await api.readLoraCh();
      final dutyCycle = await api.readLoraDutycycle();
      final dr = await api.readLoraDr();
      final adrAckLimit = await api.readLoraAdrAckLimit();
      final adrAckDelay = await api.readLoraAdrAckDelay();
      final strategy = await api.readLoraUplinkStrategy();
      final messageType = await api.readLoraMessageType();
      final retrans = await api.readLoraMaxRetransmissionTimes();
      if (!mounted) return;
      _modeIndex = (Lw001ParamHelpers.uint8(mode.data) - 1).clamp(0, 1);
      _devEui.text = Lw001ParamHelpers.bytesToHex(devEui.data);
      _appEui.text = Lw001ParamHelpers.bytesToHex(appEui.data);
      _appKey.text = Lw001ParamHelpers.bytesToHex(appKey.data);
      _devAddr.text = Lw001ParamHelpers.bytesToHex(devAddr.data);
      _appSkey.text = Lw001ParamHelpers.bytesToHex(appSkey.data);
      _nwkSkey.text = Lw001ParamHelpers.bytesToHex(nwkSkey.data);
      final region = Lw001ParamHelpers.uint8(regionResult.data);
      _selectedRegion = region.clamp(0, Lw001OptionLists.loraRegions.length - 1);
      Lw001LoraConnHelpers.applyRegion(_state, region);
      if (ch.data.length >= 2) {
        _state.ch1 = ch.data[0];
        _state.ch2 = ch.data[1];
      }
      _dutyCycle = Lw001ParamHelpers.uint8(dutyCycle.data) == 1;
      _state.dr = Lw001ParamHelpers.uint8(dr.data);
      _adrAckLimit.text = Lw001ParamHelpers.uint8(adrAckLimit.data).toString();
      _adrAckDelay.text = Lw001ParamHelpers.uint8(adrAckDelay.data).toString();
      if (strategy.data.isNotEmpty) {
        _adr = Lw001ParamHelpers.uint8(strategy.data) == 1;
        if (strategy.data.length >= 4) {
          _state.dr1 = strategy.data[2];
          _state.dr2 = strategy.data[3];
        }
      }
      _messageTypeIndex = Lw001ParamHelpers.uint8(messageType.data).clamp(0, 1);
      _maxRetransIndex = (Lw001ParamHelpers.uint8(retrans.data) - 1).clamp(0, 3);
      setState(() {});
    });
  }

  Future<void> _pickMessageType() async {
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.payloadTypes,
      selectedIndex: _messageTypeIndex,
    );
    if (index != null) setState(() => _messageTypeIndex = index);
  }

  Future<void> _pickMaxRetransmission() async {
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.retransmissionTimes,
      selectedIndex: _maxRetransIndex,
    );
    if (index != null) setState(() => _maxRetransIndex = index);
  }

  Future<void> _pickMode() async {
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.loraUploadMode,
      selectedIndex: _modeIndex,
    );
    if (index != null) setState(() => _modeIndex = index);
  }

  Future<void> _pickRegion() async {
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.loraRegions,
      selectedIndex: _selectedRegion,
    );
    if (index == null) return;
    setState(() {
      _selectedRegion = index;
      _adr = true;
      Lw001LoraConnHelpers.applyRegion(_state, index, resetValues: true);
    });
  }

  Future<void> _pickCh1() async {
    final options = Lw001LoraConnHelpers.chOptions(_state);
    final index = await showBottomPicker(context: context, options: options, selectedIndex: _state.ch1);
    if (index == null) return;
    setState(() {
      _state.ch1 = index;
      if (_state.ch2 < _state.ch1) _state.ch2 = _state.ch1;
    });
  }

  Future<void> _pickCh2() async {
    final options = List.generate(_state.maxCh - _state.ch1 + 1, (i) => '${_state.ch1 + i}');
    final index = await showBottomPicker(context: context, options: options, selectedIndex: _state.ch2 - _state.ch1);
    if (index == null) return;
    setState(() => _state.ch2 = _state.ch1 + index);
  }

  Future<void> _pickDr() async {
    final options = Lw001LoraConnHelpers.drOptions(_state);
    final selected = _state.dr - _state.minDr;
    final index = await showBottomPicker(context: context, options: options, selectedIndex: selected.clamp(0, options.length - 1));
    if (index == null) return;
    setState(() => _state.dr = _state.minDr + index);
  }

  Future<void> _pickDr1() async {
    final options = Lw001LoraConnHelpers.drOptions(_state);
    final selected = _state.dr1 - _state.minDr;
    final index = await showBottomPicker(context: context, options: options, selectedIndex: selected.clamp(0, options.length - 1));
    if (index == null) return;
    setState(() {
      _state.dr1 = _state.minDr + index;
      if (_state.dr2 < _state.dr1) _state.dr2 = _state.dr1;
    });
  }

  Future<void> _pickDr2() async {
    final options = List.generate(_state.maxDr - _state.dr1 + 1, (i) => '${_state.dr1 + i}');
    final index = await showBottomPicker(context: context, options: options, selectedIndex: _state.dr2 - _state.dr1);
    if (index == null) return;
    setState(() => _state.dr2 = _state.dr1 + index);
  }

  bool _validate() {
    final limit = int.tryParse(_adrAckLimit.text.trim());
    final delay = int.tryParse(_adrAckDelay.text.trim());
    if (limit == null || limit < 1 || limit > 255 || delay == null || delay < 1 || delay > 255) return false;
    if (_devEui.text.length != 16 || _appEui.text.length != 16) return false;
    if (_modeIndex == 0) {
      return _devAddr.text.length == 8 && _appSkey.text.length == 32 && _nwkSkey.text.length == 32;
    }
    return _appKey.text.length == 32;
  }

  Future<void> _save() async {
    if (!_validate()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Para error!')));
      return;
    }
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final region = _state.region;
      final writeActions = <Future<bool> Function()>[
        () => api.writeLoraDevEui(Lw001ParamHelpers.hexToBytes(_devEui.text)),
        () => api.writeLoraAppEui(Lw001ParamHelpers.hexToBytes(_appEui.text)),
        if (_modeIndex == 0) ...[
          () => api.writeLoraDevAddr(Lw001ParamHelpers.hexToBytes(_devAddr.text)),
          () => api.writeLoraAppSkey(Lw001ParamHelpers.hexToBytes(_appSkey.text)),
          () => api.writeLoraNwkSkey(Lw001ParamHelpers.hexToBytes(_nwkSkey.text)),
        ] else
          () => api.writeLoraAppKey(Lw001ParamHelpers.hexToBytes(_appKey.text)),
        () => api.writeLoraMode([_modeIndex + 1]),
        () => api.writeLoraRegion([region]),
        () => api.writeLoraMessageType([_messageTypeIndex]),
        if (_messageTypeIndex == 1)
          () => api.writeLoraMaxRetransmissionTimes([_maxRetransIndex + 1]),
        if (Lw001LoraConnHelpers.shouldWriteCh(region))
          () => api.writeLoraCh([_state.ch1, _state.ch2]),
        if (Lw001LoraConnHelpers.shouldWriteDutyCycle(region))
          () => api.writeLoraDutycycle([_dutyCycle ? 1 : 0]),
        if (Lw001LoraConnHelpers.shouldWriteDr(region)) () => api.writeLoraDr([_state.dr]),
        () => api.writeLoraAdrAckLimit([int.parse(_adrAckLimit.text)]),
        () => api.writeLoraAdrAckDelay([int.parse(_adrAckDelay.text)]),
        () => api.writeLoraUplinkStrategy(
          Lw001DataCodec.encodeLoraUplinkStrategy(adr: _adr, dr1: _state.dr1, dr2: _state.dr2),
        ),
      ];
      var ok = true;
      for (final write in writeActions) {
        if (!widget.session.client.isConnected) {
          ok = false;
          break;
        }
        if (!await write()) {
          ok = false;
          break;
        }
      }
      if (ok && widget.session.client.isConnected) {
        ok = await api.writeRebootEmpty();
      }
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _devEui.dispose();
    _appEui.dispose();
    _appKey.dispose();
    _devAddr.dispose();
    _appSkey.dispose();
    _nwkSkey.dispose();
    _adrAckLimit.dispose();
    _adrAckDelay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Connection Setting',
      showSave: true,
      onSave: _save,
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(child: SettingsLabelRow(label: 'Upload Mode', child: BlueValueButton(text: Lw001OptionLists.loraUploadMode[_modeIndex], onTap: _pickMode))),
          SettingsCard(child: SettingsLabelRow(label: 'DevEUI', child: Expanded(child: SettingsHexField(controller: _devEui, hint: '16 hex chars', maxLength: 16)))),
          SettingsCard(child: SettingsLabelRow(label: 'AppEUI', child: Expanded(child: SettingsHexField(controller: _appEui, hint: '16 hex chars', maxLength: 16)))),
          if (_modeIndex == 0) ...[
            SettingsCard(child: SettingsLabelRow(label: 'DevAddr', child: Expanded(child: SettingsHexField(controller: _devAddr, hint: '8 hex chars', maxLength: 8)))),
            SettingsCard(child: SettingsLabelRow(label: 'AppSKey', child: Expanded(child: SettingsHexField(controller: _appSkey, hint: '32 hex chars', maxLength: 32)))),
            SettingsCard(child: SettingsLabelRow(label: 'NwkSKey', child: Expanded(child: SettingsHexField(controller: _nwkSkey, hint: '32 hex chars', maxLength: 32)))),
          ] else
            SettingsCard(child: SettingsLabelRow(label: 'AppKey', child: Expanded(child: SettingsHexField(controller: _appKey, hint: '32 hex chars', maxLength: 32)))),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Message Type',
              child: BlueValueButton(
                text: Lw001OptionLists.payloadTypes[_messageTypeIndex],
                onTap: _pickMessageType,
              ),
            ),
          ),
          if (_messageTypeIndex == 1)
            SettingsCard(
              child: SettingsLabelRow(
                label: 'Max Retransmission Times',
                child: BlueValueButton(
                  text: Lw001OptionLists.retransmissionTimes[_maxRetransIndex],
                  onTap: _pickMaxRetransmission,
                ),
              ),
            ),
          SettingsCard(child: SettingsLabelRow(label: 'Region', child: BlueValueButton(text: Lw001OptionLists.loraRegions[_selectedRegion], onTap: _pickRegion))),
          SettingsCard(child: SettingsSwitchRow(label: 'Advanced Setting', value: _advanced, onChanged: (v) => setState(() => _advanced = v))),
          if (_advanced) ...[
            if (_state.showCh) ...[
              SettingsCard(child: SettingsLabelRow(label: 'CH1', child: BlueValueButton(text: '${_state.ch1}', onTap: _pickCh1))),
              SettingsCard(child: SettingsLabelRow(label: 'CH2', child: BlueValueButton(text: '${_state.ch2}', onTap: _pickCh2))),
            ],
            if (_state.showDr)
              SettingsCard(child: SettingsLabelRow(label: 'DR (Join)', child: BlueValueButton(text: '${_state.dr}', onTap: _pickDr))),
            SettingsCard(child: SettingsSwitchRow(label: 'ADR', value: _adr, onChanged: (v) => setState(() => _adr = v))),
            if (!_adr) ...[
              SettingsCard(child: SettingsLabelRow(label: 'DR1', child: BlueValueButton(text: '${_state.dr1}', onTap: _pickDr1))),
              SettingsCard(child: SettingsLabelRow(label: 'DR2', child: BlueValueButton(text: '${_state.dr2}', onTap: _pickDr2))),
            ],
            if (_state.showDutyCycle)
              SettingsCard(child: SettingsSwitchRow(label: 'Duty Cycle', value: _dutyCycle, onChanged: (v) => setState(() => _dutyCycle = v))),
            SettingsCard(child: SettingsLabelRow(label: 'ADR ACK Limit', child: SettingsTextField(controller: _adrAckLimit, hint: '1~255', maxLength: 3))),
            SettingsCard(child: SettingsLabelRow(label: 'ADR ACK Delay', child: SettingsTextField(controller: _adrAckDelay, hint: '1~255', maxLength: 3))),
          ],
        ],
      ),
    );
  }
}
