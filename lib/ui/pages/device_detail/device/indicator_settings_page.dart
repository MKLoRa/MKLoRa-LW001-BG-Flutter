import 'package:flutter/material.dart';

import '../../../../../ble/lw001_data_codec.dart';
import '../../../../../ble/lw001_device_session.dart';
import '../../../../../ble/lw001_param_helpers.dart';
import '../../../../../ble/lw001_protocol_named_api.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class IndicatorSettingsPage extends StatefulWidget {
  const IndicatorSettingsPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<IndicatorSettingsPage> createState() => _IndicatorSettingsPageState();
}

class _IndicatorSettingsPageState extends State<IndicatorSettingsPage> {
  bool _tamper = false;
  bool _lowPower = false;
  bool _bleFix = false;
  bool _bleFixSuccess = false;
  bool _bleFixFail = false;
  bool _gpsFix = false;
  bool _gpsFixSuccess = false;
  bool _gpsFixFail = false;
  bool _wifiFix = false;
  bool _wifiFixSuccess = false;
  bool _wifiFixFail = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final result = await widget.session.protocol.readIndicatorStatus();
      if (!mounted || result.data.isEmpty) return;
      final value = Lw001ParamHelpers.bytesToInt(result.data);
      final decoded = Lw001DataCodec.decodeIndicator(value);
      setState(() {
        _tamper = decoded['tamper']!;
        _lowPower = decoded['lowPower']!;
        _bleFix = decoded['bleFix']!;
        _bleFixSuccess = decoded['bleFixSuccess']!;
        _bleFixFail = decoded['bleFixFail']!;
        _gpsFix = decoded['gpsFix']!;
        _gpsFixSuccess = decoded['gpsFixSuccess']!;
        _gpsFixFail = decoded['gpsFixFail']!;
        _wifiFix = decoded['wifiFix']!;
        _wifiFixSuccess = decoded['wifiFixSuccess']!;
        _wifiFixFail = decoded['wifiFixFail']!;
      });
    });
  }

  Future<void> _save() async {
    await runWithBleLoading(context, () async {
      final bytes = Lw001DataCodec.encodeIndicatorBytes(
        tamper: _tamper,
        lowPower: _lowPower,
        bleFix: _bleFix,
        bleFixSuccess: _bleFixSuccess,
        bleFixFail: _bleFixFail,
        gpsFix: _gpsFix,
        gpsFixSuccess: _gpsFixSuccess,
        gpsFixFail: _gpsFixFail,
        wifiFix: _wifiFix,
        wifiFixSuccess: _wifiFixSuccess,
        wifiFixFail: _wifiFixFail,
      );
      final ok = await widget.session.protocol.writeIndicatorStatus(bytes);
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Indicator Settings',
      showSave: true,
      onSave: _save,
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsSwitchRow(
                  label: 'Tamper Alarm',
                  value: _tamper,
                  onChanged: (v) => setState(() => _tamper = v),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'Low-power',
                  value: _lowPower,
                  onChanged: (v) => setState(() => _lowPower = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsSwitchRow(
                  label: 'BLE In Fix',
                  value: _bleFix,
                  onChanged: (v) => setState(() => _bleFix = v),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'BLE Fix Successful',
                  value: _bleFixSuccess,
                  onChanged: (v) => setState(() => _bleFixSuccess = v),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'BLE Fail To Fix',
                  value: _bleFixFail,
                  onChanged: (v) => setState(() => _bleFixFail = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsSwitchRow(
                  label: 'GPS In Fix',
                  value: _gpsFix,
                  onChanged: (v) => setState(() => _gpsFix = v),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'GPS Fix Successful',
                  value: _gpsFixSuccess,
                  onChanged: (v) => setState(() => _gpsFixSuccess = v),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'GPS Fail To Fix',
                  value: _gpsFixFail,
                  onChanged: (v) => setState(() => _gpsFixFail = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsSwitchRow(
                  label: 'WIFI In Fix',
                  value: _wifiFix,
                  onChanged: (v) => setState(() => _wifiFix = v),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'WIFI Fix Successful',
                  value: _wifiFixSuccess,
                  onChanged: (v) => setState(() => _wifiFixSuccess = v),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'WIFI Fail To Fix',
                  value: _wifiFixFail,
                  onChanged: (v) => setState(() => _wifiFixFail = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
