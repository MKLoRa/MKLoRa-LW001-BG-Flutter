import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';
import 'auxiliary/active_state_count_page.dart';
import 'auxiliary/downlink_for_pos_page.dart';
import 'auxiliary/man_down_detection_page.dart';
import 'auxiliary/vibration_detection_page.dart';

class AuxiliaryOperationPage extends StatefulWidget {
  const AuxiliaryOperationPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<AuxiliaryOperationPage> createState() => _AuxiliaryOperationPageState();
}

class _AuxiliaryOperationPageState extends State<AuxiliaryOperationPage> {
  var _tamperAlarm = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final result = await widget.session.protocol.readTamperAlarm();
      if (!mounted) return;
      setState(() {
        _tamperAlarm = Lw001ParamHelpers.uint8(result.data) == 1;
      });
    });
  }

  Future<void> _toggleTamperAlarm() async {
    final next = !_tamperAlarm;
    setState(() => _tamperAlarm = next);
    await runWithBleLoading(context, () async {
      final ok = await widget.session.protocol.writeTamperAlarm([next ? 1 : 0]);
      if (!mounted) return;
      if (!ok) {
        setState(() => _tamperAlarm = !next);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Opps！Save failed. Please check the input characters and try again.',
            ),
          ),
        );
        return;
      }
      final result = await widget.session.protocol.readTamperAlarm();
      if (!mounted) return;
      setState(() {
        _tamperAlarm = Lw001ParamHelpers.uint8(result.data) == 1;
      });
      await saveWithToast(context, () async => true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Auxiliary Operation',
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsNavRow(
                  title: 'Downlink for Position',
                  onTap: () => _push(context, DownlinkForPosPage(session: widget.session)),
                ),
                const SettingsDivider(),
                SettingsNavRow(
                  title: 'Shock Detection',
                  onTap: () => _push(context, VibrationDetectionPage(session: widget.session)),
                ),
                const SettingsDivider(),
                SettingsNavRow(
                  title: 'ManDown Detection',
                  onTap: () => _push(context, ManDownDetectionPage(session: widget.session)),
                ),
                const SettingsDivider(),
                SettingsNavRow(
                  title: 'Active State Count',
                  onTap: () => _push(context, ActiveStateCountPage(session: widget.session)),
                ),
                const SettingsDivider(),
                SettingsSwitchRow(
                  label: 'Tamper Alarm',
                  value: _tamperAlarm,
                  onChanged: (_) => _toggleTamperAlarm(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }
}
