import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/theme/device_detail_theme.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/bottom_picker_dialog.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

/// On/off settings — aligned with native [OnOffActivity].
class OnOffSettingsPage extends StatefulWidget {
  const OnOffSettingsPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<OnOffSettingsPage> createState() => _OnOffSettingsPageState();
}

class _OnOffSettingsPageState extends State<OnOffSettingsPage> {
  var _showOnOffMethod = false;
  var _showAutoPowerOn = false;

  var _onOffMethodIndex = 0;
  var _magnetEnable = false;
  var _defaultModeIndex = 0;
  var _autoPowerOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final firmware = await widget.session.deviceInfoApi.readFirmwareRevision();
      _showOnOffMethod = Lw001OptionLists.isFirmwareAtLeast(
        firmware.isEmpty ? 'V1.1.0' : firmware,
        'V1.0.7',
      );
      _showAutoPowerOn = widget.session.deviceInfo.deviceType == 0x21;

      final reads = <Future<Lw001ParamResult>>[
        api.readReedSwitch(),
        api.readPowerStatus(),
      ];
      if (_showOnOffMethod) reads.add(api.readOnOffMethod());
      if (_showAutoPowerOn) reads.add(api.readAutoPowerOnEnable());

      final results = await Future.wait(reads);
      if (!mounted) return;

      var index = 0;
      _magnetEnable = Lw001ParamHelpers.uint8(results[index++].data) == 1;
      _defaultModeIndex = Lw001ParamHelpers.uint8(results[index++].data)
          .clamp(0, Lw001OptionLists.defaultPowerModes.length - 1);
      if (_showOnOffMethod) {
        _onOffMethodIndex = Lw001ParamHelpers.uint8(results[index++].data)
            .clamp(0, Lw001OptionLists.onOffMethods.length - 1);
      }
      if (_showAutoPowerOn) {
        _autoPowerOn = Lw001ParamHelpers.uint8(results[index].data) == 1;
      }
      setState(() {});
    });
  }

  Future<void> _pickOnOffMethod() async {
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.onOffMethods,
      selectedIndex: _onOffMethodIndex,
    );
    if (index == null || index == _onOffMethodIndex || !mounted) return;

    final previous = _onOffMethodIndex;
    setState(() => _onOffMethodIndex = index);
    await runWithBleLoading(context, () async {
      final ok = await widget.session.protocol.writeOnOffMethod([index]);
      if (!mounted) return;
      if (!ok) {
        setState(() => _onOffMethodIndex = previous);
      }
      showProtocolResultToast(context, ok: ok);
    });
  }

  Future<void> _toggleMagnet(bool value) async {
    setState(() => _magnetEnable = value);
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeReedSwitch([value ? 1 : 0]);
      if (!ok) {
        if (mounted) setState(() => _magnetEnable = !value);
        if (mounted) showProtocolResultToast(context, ok: false);
        return;
      }
      final result = await api.readReedSwitch();
      if (!mounted) return;
      setState(() => _magnetEnable = Lw001ParamHelpers.uint8(result.data) == 1);
      showProtocolResultToast(context, ok: true);
    });
  }

  Future<void> _pickDefaultMode() async {
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.defaultPowerModes,
      selectedIndex: _defaultModeIndex,
    );
    if (index == null || index == _defaultModeIndex || !mounted) return;

    final previous = _defaultModeIndex;
    setState(() => _defaultModeIndex = index);
    await runWithBleLoading(context, () async {
      final ok = await widget.session.protocol.writePowerStatus([index]);
      if (!mounted) return;
      if (!ok) {
        setState(() => _defaultModeIndex = previous);
      }
      showProtocolResultToast(context, ok: ok);
    });
  }

  Future<void> _toggleAutoPowerOn(bool value) async {
    setState(() => _autoPowerOn = value);
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeAutoPowerOnEnable([value ? 1 : 0]);
      if (!ok) {
        if (mounted) setState(() => _autoPowerOn = !value);
        if (mounted) showProtocolResultToast(context, ok: false);
        return;
      }
      final result = await api.readAutoPowerOnEnable();
      if (!mounted) return;
      setState(() => _autoPowerOn = Lw001ParamHelpers.uint8(result.data) == 1);
      showProtocolResultToast(context, ok: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'On/off Settings',
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_showOnOffMethod) ...[
                  SettingsLabelRow(
                    label: 'ON/Off Method',
                    child: BlueValueButton(
                      text: Lw001OptionLists.onOffMethods[_onOffMethodIndex],
                      onTap: _pickOnOffMethod,
                    ),
                  ),
                  const SettingsDivider(),
                ],
                SettingsSwitchRow(
                  label: 'Off By Magnet',
                  value: _magnetEnable,
                  onChanged: _toggleMagnet,
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Default  Mode',
                  child: BlueValueButton(
                    text: Lw001OptionLists.defaultPowerModes[_defaultModeIndex],
                    onTap: _pickDefaultMode,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '*Default Operating mode after the device is repowered',
                  style: TextStyle(fontSize: 12, color: DeviceDetailTheme.textPrimary),
                ),
                if (_showAutoPowerOn) ...[
                  const SettingsDivider(),
                  SettingsSwitchRow(
                    label: 'Auto Power On',
                    value: _autoPowerOn,
                    onChanged: _toggleAutoPowerOn,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '*When the battery run out, the device will be turned on when the device is in charged.',
                    style: TextStyle(fontSize: 12, color: DeviceDetailTheme.textPrimary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
