import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class PosBleAndGpsFixPage extends StatefulWidget {
  const PosBleAndGpsFixPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<PosBleAndGpsFixPage> createState() => _PosBleAndGpsFixPageState();
}

class _PosBleAndGpsFixPageState extends State<PosBleAndGpsFixPage> {
  final _bleInterval = TextEditingController();
  final _gpsInterval = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final ble = await api.readOutdoorBleReportInterval();
      final gps = await api.readOutdoorGpsReportInterval();
      if (!mounted) return;
      _bleInterval.text = Lw001ParamHelpers.bytesToInt(ble.data).toString();
      _gpsInterval.text = Lw001ParamHelpers.bytesToInt(gps.data).toString();
      setState(() {});
    });
  }

  Future<void> _save() async {
    final ble = int.tryParse(_bleInterval.text.trim());
    final gps = int.tryParse(_gpsInterval.text.trim());
    if (ble == null ||
        ble < 1 ||
        ble > 100 ||
        gps == null ||
        gps < 1 ||
        gps > 14400) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Para error!')),
        );
      }
      return;
    }
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeOutdoorBleReportInterval([ble]);
      ok = ok && await api.writeOutdoorGpsReportInterval(Lw001ParamHelpers.uint16Bytes(gps));
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _bleInterval.dispose();
    _gpsInterval.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'BLE&GPS Fix',
      showSave: true,
      onSave: _save,
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsLabelRow(
                  label: 'Outdoor BLE Report Interval',
                  child: SettingsTextField(
                    controller: _bleInterval,
                    hint: '1~100',
                    maxLength: 3,
                    suffix: 'Mins',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Outdoor GPS Report Interval',
                  child: SettingsTextField(
                    controller: _gpsInterval,
                    hint: '1~14400',
                    maxLength: 5,
                    suffix: 'Mins',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
