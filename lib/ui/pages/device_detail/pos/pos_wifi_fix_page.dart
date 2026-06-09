import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class PosWifiFixPage extends StatefulWidget {
  const PosWifiFixPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<PosWifiFixPage> createState() => _PosWifiFixPageState();
}

class _PosWifiFixPageState extends State<PosWifiFixPage> {
  final _timeout = TextEditingController();
  final _bssidNumber = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final timeout = await api.readWifiPosTimeout();
      final bssidNumber = await api.readWifiPosBssidNumber();
      if (!mounted) return;
      _timeout.text = Lw001ParamHelpers.uint8(timeout.data).toString();
      _bssidNumber.text = Lw001ParamHelpers.uint8(bssidNumber.data).toString();
      setState(() {});
    });
  }

  Future<void> _save() async {
    final timeout = int.tryParse(_timeout.text.trim());
    final bssidNumber = int.tryParse(_bssidNumber.text.trim());
    if (timeout == null ||
        timeout < 1 ||
        timeout > 5 ||
        bssidNumber == null ||
        bssidNumber < 1 ||
        bssidNumber > 5) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Para error!')),
        );
      }
      return;
    }
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final ok1 = await api.writeWifiPosTimeout([timeout]);
      final ok2 = await api.writeWifiPosBssidNumber([bssidNumber]);
      if (mounted) await saveWithToast(context, () async => ok1 && ok2);
    });
  }

  @override
  void dispose() {
    _timeout.dispose();
    _bssidNumber.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'WIFI Fix',
      showSave: true,
      onSave: _save,
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Positioning Timeout',
              child: SettingsTextField(
                controller: _timeout,
                hint: '1~5',
                maxLength: 1,
                suffix: 'x2s',
              ),
            ),
          ),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Number Of BSSID',
              child: SettingsTextField(
                controller: _bssidNumber,
                hint: '1~5',
                maxLength: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
