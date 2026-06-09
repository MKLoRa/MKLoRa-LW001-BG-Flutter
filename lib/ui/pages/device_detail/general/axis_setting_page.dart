import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class AxisSettingPage extends StatefulWidget {
  const AxisSettingPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<AxisSettingPage> createState() => _AxisSettingPageState();
}

class _AxisSettingPageState extends State<AxisSettingPage> {
  static const _saveFailedMessage =
      'Opps！Save failed. Please check the input characters and try again.';

  final _wakeupThreshold = TextEditingController();
  final _wakeupDuration = TextEditingController();
  final _motionThreshold = TextEditingController();
  final _motionDuration = TextEditingController();
  final _shockThreshold = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final wakeup = await api.readAccWakeupCondition();
      final motion = await api.readAccMotionCondition();
      final shock = await api.readAccShockThreshold();
      if (!mounted) return;
      if (wakeup.data.length >= 2) {
        _wakeupThreshold.text = Lw001ParamHelpers.uint8(wakeup.data).toString();
        _wakeupDuration.text = Lw001ParamHelpers.uint8(wakeup.data.sublist(1)).toString();
      }
      if (motion.data.length >= 2) {
        _motionThreshold.text = Lw001ParamHelpers.uint8(motion.data).toString();
        _motionDuration.text = Lw001ParamHelpers.uint8(motion.data.sublist(1)).toString();
      }
      _shockThreshold.text = Lw001ParamHelpers.uint8(shock.data).toString();
      setState(() {});
    });
  }

  bool _validate() {
    final wakeTh = int.tryParse(_wakeupThreshold.text.trim());
    final wakeDur = int.tryParse(_wakeupDuration.text.trim());
    final motionTh = int.tryParse(_motionThreshold.text.trim());
    final motionDur = int.tryParse(_motionDuration.text.trim());
    final shock = int.tryParse(_shockThreshold.text.trim());
    if (wakeTh == null || wakeTh < 1 || wakeTh > 20) return false;
    if (wakeDur == null || wakeDur < 1 || wakeDur > 10) return false;
    if (motionTh == null || motionTh < 10 || motionTh > 250) return false;
    if (motionDur == null || motionDur < 1 || motionDur > 50) return false;
    if (shock == null || shock < 10 || shock > 255) return false;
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
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeAccWakeupCondition(
        Lw001DataCodec.encodeAccCondition(
          int.parse(_wakeupThreshold.text.trim()),
          int.parse(_wakeupDuration.text.trim()),
        ),
      );
      ok = ok &&
          await api.writeAccMotionCondition(
            Lw001DataCodec.encodeAccCondition(
              int.parse(_motionThreshold.text.trim()),
              int.parse(_motionDuration.text.trim()),
            ),
          );
      ok = ok &&
          await api.writeAccShockThreshold(
            [int.parse(_shockThreshold.text.trim())],
          );
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _wakeupThreshold.dispose();
    _wakeupDuration.dispose();
    _motionThreshold.dispose();
    _motionDuration.dispose();
    _shockThreshold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: '3-Axis Settings',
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
                  label: 'Wakeup Threshold',
                  child: SettingsTextField(
                    controller: _wakeupThreshold,
                    hint: '1~20',
                    maxLength: 2,
                    suffix: 'x16mg',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Wakeup Duration',
                  child: SettingsTextField(
                    controller: _wakeupDuration,
                    hint: '1~10',
                    maxLength: 2,
                    suffix: 'x10ms',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Motion Threshold',
                  child: SettingsTextField(
                    controller: _motionThreshold,
                    hint: '10~250',
                    maxLength: 3,
                    suffix: 'x2mg',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Motion Duration',
                  child: SettingsTextField(
                    controller: _motionDuration,
                    hint: '1~50',
                    maxLength: 2,
                    suffix: 'x5ms',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Shock Thresholds',
                  child: SettingsTextField(
                    controller: _shockThreshold,
                    hint: '10~255',
                    maxLength: 3,
                    suffix: 'x10mg',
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
