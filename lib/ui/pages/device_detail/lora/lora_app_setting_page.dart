import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class LoRaAppSettingPage extends StatefulWidget {
  const LoRaAppSettingPage({super.key, required this.session});
  final Lw001DeviceSession session;
  @override
  State<LoRaAppSettingPage> createState() => _LoRaAppSettingPageState();
}

class _LoRaAppSettingPageState extends State<LoRaAppSettingPage> {
  final _syncInterval = TextEditingController();
  final _reconnectInterval = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final sync = await api.readLoraTimeSyncInterval();
      final reconnect = await api.readLoraReconnectInterval();
      if (!mounted) return;
      _syncInterval.text = Lw001ParamHelpers.uint8(sync.data).toString();
      _reconnectInterval.text = Lw001ParamHelpers.uint8(reconnect.data).toString();
    });
  }

  Future<void> _save() async {
    final sync = int.tryParse(_syncInterval.text.trim());
    final reconnect = int.tryParse(_reconnectInterval.text.trim());
    if (sync == null || sync > 255 || reconnect == null || reconnect > 30) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Para error!')));
      return;
    }
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final ok = (await Future.wait([
        api.writeLoraTimeSyncInterval([sync]),
        api.writeLoraReconnectInterval([reconnect]),
      ])).every((r) => r);
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _syncInterval.dispose();
    _reconnectInterval.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Application Setting',
      showSave: true,
      onSave: _save,
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(child: SettingsLabelRow(label: 'Time Sync Interval', child: SettingsTextField(controller: _syncInterval, hint: '0~255', maxLength: 3, suffix: 'H'))),
          SettingsCard(child: SettingsLabelRow(label: 'Reconnect Interval', child: SettingsTextField(controller: _reconnectInterval, hint: '0~30', maxLength: 2, suffix: 'Days'))),
        ],
      ),
    );
  }
}
