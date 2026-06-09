import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/common_confirm_dialog.dart';
import '../../../../../ui/widgets/device_detail/bottom_picker_dialog.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';
import 'broadcast_content_page.dart';

class BleSettingsPage extends StatefulWidget {
  const BleSettingsPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<BleSettingsPage> createState() => _BleSettingsPageState();
}

class _BleSettingsPageState extends State<BleSettingsPage> {
  final _advInterval = TextEditingController();
  final _advTimeout = TextEditingController();

  var _beaconMode = false;
  var _connectable = false;
  var _scanTypeIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final beacon = await api.readBeaconEnable();
      final connectable = await api.readConnectable();
      final interval = await api.readAdvInterval();
      final timeout = await api.readAdvTimeout();
      final scanType = await api.readBleScanType();
      if (!mounted) return;
      _beaconMode = Lw001ParamHelpers.uint8(beacon.data) == 1;
      _connectable = Lw001ParamHelpers.uint8(connectable.data) == 1;
      _advInterval.text = Lw001ParamHelpers.uint8(interval.data).toString();
      _advTimeout.text = Lw001ParamHelpers.uint8(timeout.data).toString();
      _scanTypeIndex = Lw001OptionLists.bleScanTypePickerIndex(
        Lw001ParamHelpers.uint8(scanType.data),
      );
      setState(() {});
    });
  }

  Future<void> _toggleConnectable() async {
    final message = _connectable
        ? 'Are you sure to make the device unconnectable？'
        : 'Are you sure to make the device connectable？';
    final ok = await showCommonConfirmDialog(
      context: context,
      title: 'Warning!',
      message: message,
    );
    if (ok != true || !mounted) return;
    setState(() => _connectable = !_connectable);
  }

  Future<void> _pickScanType() async {
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.bleScanTypes,
      selectedIndex: _scanTypeIndex,
    );
    if (index != null) setState(() => _scanTypeIndex = index);
  }

  static const _saveFailedMessage =
      'Opps！Save failed. Please check the input characters and try again.';

  bool _validate() {
    if (_beaconMode) {
      final interval = int.tryParse(_advInterval.text.trim());
      if (interval == null || interval < 1 || interval > 100) return false;
    } else {
      final timeout = int.tryParse(_advTimeout.text.trim());
      if (timeout == null || timeout < 1 || timeout > 60) return false;
    }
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
    final interval = int.tryParse(_advInterval.text.trim()) ?? 1;
    final timeout = int.tryParse(_advTimeout.text.trim()) ?? 1;
    final scanType = Lw001OptionLists.bleScanTypeDeviceValue(_scanTypeIndex);

    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeBeaconEnable([_beaconMode ? 1 : 0]);
      if (_beaconMode) {
        ok = ok && await api.writeConnectable([_connectable ? 1 : 0]);
        ok = ok && await api.writeAdvInterval([interval]);
      } else {
        ok = ok && await api.writeAdvTimeout([timeout]);
      }
      ok = ok && await api.writeBleScanType([scanType]);
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _advInterval.dispose();
    _advTimeout.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Bluetooth Settings',
      showSave: true,
      onSave: _save,
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsNavRow(
                  title: 'Broadcast Content',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BroadcastContentPage(session: widget.session),
                    ),
                  ),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'Beacon Mode',
                  value: _beaconMode,
                  onChanged: (value) => setState(() => _beaconMode = value),
                ),
                if (_beaconMode) ...[
                  const SettingsDivider(),
                  SettingsSwitchRow(
                    label: 'Connectable',
                    value: _connectable,
                    onChanged: (_) => _toggleConnectable(),
                  ),
                  const SettingsDivider(),
                  SettingsLabelRow(
                    label: 'ADV Interval',
                    child: SettingsTextField(
                      controller: _advInterval,
                      hint: '1~100',
                      maxLength: 3,
                      suffix: 'x 100ms',
                    ),
                  ),
                ] else ...[
                  const SettingsDivider(),
                  SettingsLabelRow(
                    label: 'Broadcast Timeout',
                    child: SettingsTextField(
                      controller: _advTimeout,
                      hint: '1~60',
                      maxLength: 2,
                      suffix: 'Mins',
                    ),
                  ),
                ],
              ],
            ),
          ),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Scanning Type/PHY',
              child: BlueValueButton(
                text: Lw001OptionLists.bleScanTypes[_scanTypeIndex],
                onTap: _pickScanType,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
