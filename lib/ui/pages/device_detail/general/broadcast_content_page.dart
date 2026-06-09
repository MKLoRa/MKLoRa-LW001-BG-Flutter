import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/theme/device_detail_theme.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class BroadcastContentPage extends StatefulWidget {
  const BroadcastContentPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<BroadcastContentPage> createState() => _BroadcastContentPageState();
}

class _BroadcastContentPageState extends State<BroadcastContentPage> {
  static const _saveFailedMessage =
      'Opps！Save failed. Please check the input characters and try again.';
  static final _uuidPattern = RegExp(
    r'^[A-Fa-f0-9]{8}-(?:[A-Fa-f0-9]{4}-){3}[A-Fa-f0-9]{12}$',
  );

  final _advName = TextEditingController();
  final _uuid = TextEditingController();
  final _major = TextEditingController();
  final _minor = TextEditingController();

  var _rssiIndex = 127;
  var _txPowerIndex = 6;
  var _formattingUuid = false;

  @override
  void initState() {
    super.initState();
    _uuid.addListener(_onUuidChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final name = await api.readAdvName();
      final uuid = await api.readAdvUuid();
      final major = await api.readAdvMajor();
      final minor = await api.readAdvMinor();
      final rssi = await api.readAdvRssi();
      final txPower = await api.readAdvTxPower();
      if (!mounted) return;
      _advName.text = Lw001ParamHelpers.bytesToString(name.data);
      _formattingUuid = true;
      _uuid.text = _formatUuid(Lw001ParamHelpers.bytesToHex(uuid.data));
      _formattingUuid = false;
      _major.text = Lw001ParamHelpers.uint16(major.data).toString();
      _minor.text = Lw001ParamHelpers.uint16(minor.data).toString();
      final rssiValue = Lw001ParamHelpers.byte0(rssi.data);
      _rssiIndex = (rssiValue + 127).clamp(0, 127);
      final tx = Lw001ParamHelpers.byte0(txPower.data);
      _txPowerIndex = Lw001OptionLists.txPowerLevels.indexOf(tx);
      if (_txPowerIndex < 0) _txPowerIndex = 6;
      setState(() {});
    });
  }

  void _onUuidChanged() {
    if (_formattingUuid) return;
    final input = _uuid.text;
    if (_uuidPattern.hasMatch(input)) return;

    String? formatted;
    if (input.length == 9 && !input.endsWith('-')) {
      formatted = '${input.substring(0, 8)}-${input.substring(8)}';
    } else if (input.length == 14 && !input.endsWith('-')) {
      formatted = '${input.substring(0, 13)}-${input.substring(13)}';
    } else if (input.length == 19 && !input.endsWith('-')) {
      formatted = '${input.substring(0, 18)}-${input.substring(18)}';
    } else if (input.length == 24 && !input.endsWith('-')) {
      formatted = '${input.substring(0, 23)}-${input.substring(23)}';
    } else if (input.length == 32 && !input.contains('-')) {
      formatted = _formatUuid(input);
    }
    if (formatted == null || formatted == input) return;

    _formattingUuid = true;
    _uuid.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
    _formattingUuid = false;
  }

  String _formatUuid(String hex) {
    final cleaned = hex.replaceAll(':', '').replaceAll('-', '');
    if (cleaned.length != 32) return cleaned;
    return '${cleaned.substring(0, 8)}-'
        '${cleaned.substring(8, 12)}-'
        '${cleaned.substring(12, 16)}-'
        '${cleaned.substring(16, 20)}-'
        '${cleaned.substring(20)}';
  }

  bool _validate() {
    final name = _advName.text.trim();
    if (name.isEmpty) return false;
    final uuid = _uuid.text.trim();
    if (uuid.length != 36) return false;
    final major = int.tryParse(_major.text.trim());
    if (major == null || major < 0 || major > 65535) return false;
    final minor = int.tryParse(_minor.text.trim());
    if (minor == null || minor < 0 || minor > 65535) return false;
    return true;
  }

  Future<void> _save() async {
    if (!_validate()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(_saveFailedMessage)),
        );
      }
      return;
    }
    final uuidHex = _uuid.text.trim().replaceAll('-', '');
    final major = int.parse(_major.text.trim());
    final minor = int.parse(_minor.text.trim());
    final rssi = _rssiIndex - 127;
    final txPower = Lw001OptionLists.txPowerLevels[_txPowerIndex];

    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeAdvName(utf8.encode(_advName.text.trim()));
      ok = ok && await api.writeAdvUuid(Lw001ParamHelpers.hexToBytes(uuidHex));
      ok = ok && await api.writeAdvMajor(Lw001ParamHelpers.uint16Bytes(major));
      ok = ok && await api.writeAdvMinor(Lw001ParamHelpers.uint16Bytes(minor));
      ok = ok && await api.writeAdvRssi([rssi & 0xFF]);
      ok = ok && await api.writeAdvTxPower([txPower & 0xFF]);
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _uuid.removeListener(_onUuidChanged);
    _advName.dispose();
    _uuid.dispose();
    _major.dispose();
    _minor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rssi = _rssiIndex - 127;
    final txPower = Lw001OptionLists.txPowerLevels[_txPowerIndex];
    return DetailScaffold(
      title: 'Broadcast Content',
      showSave: true,
      onSave: _save,
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: SettingsLabelRow(
              label: 'ADV Name',
              child: SettingsTextField(
                controller: _advName,
                hint: '1~13 Characters',
                maxLength: 13,
                width: 180,
                keyboardType: TextInputType.text,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[ -~]')),
                ],
              ),
            ),
          ),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Proximity UUID',
              child: SettingsTextField(
                controller: _uuid,
                hint: '16 Bytes',
                maxLength: 36,
                width: 180,
                keyboardType: TextInputType.text,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[-0-9a-fA-F]')),
                ],
              ),
            ),
          ),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Major',
              child: SettingsTextField(
                controller: _major,
                hint: '0~65535',
                maxLength: 5,
              ),
            ),
          ),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Minor',
              child: SettingsTextField(
                controller: _minor,
                hint: '0~65535',
                maxLength: 5,
              ),
            ),
          ),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'RSSI@1m',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: DeviceDetailTheme.textPrimary,
                  ),
                ),
                const Text(
                  '(-127dBm~0dBm)',
                  style: TextStyle(
                    fontSize: 12,
                    color: DeviceDetailTheme.textSecondary,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: _rssiIndex.toDouble(),
                        min: 0,
                        max: 127,
                        activeColor: DeviceDetailTheme.primary,
                        onChanged: (v) => setState(() => _rssiIndex = v.round()),
                      ),
                    ),
                    SizedBox(
                      width: 70,
                      child: Text(
                        '${rssi}dBm',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Tx Power',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: DeviceDetailTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  Lw001OptionLists.txPowerRangeHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: DeviceDetailTheme.textSecondary,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: _txPowerIndex.toDouble(),
                        min: 0,
                        max: (Lw001OptionLists.txPowerLevels.length - 1).toDouble(),
                        activeColor: DeviceDetailTheme.primary,
                        onChanged: (v) => setState(() => _txPowerIndex = v.round()),
                      ),
                    ),
                    SizedBox(
                      width: 70,
                      child: Text(
                        '${txPower}dBm',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
