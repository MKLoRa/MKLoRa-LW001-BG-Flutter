import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class PosGpsFixLPage extends StatefulWidget {
  const PosGpsFixLPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<PosGpsFixLPage> createState() => _PosGpsFixLPageState();
}

class _PosGpsFixLPageState extends State<PosGpsFixLPage> {
  final _coarseTimeout = TextEditingController();
  final _pdopLimit = TextEditingController();
  final _timeBudget = TextEditingController();
  var _extremeMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final coarse = await api.readGpsCoarseTimeout();
      final pdop = await api.readGpsPdopLimit();
      final budget = await api.readGpsTimeBudget();
      final extreme = await api.readGpsExtremeMode();
      if (!mounted) return;
      _coarseTimeout.text = Lw001ParamHelpers.uint16(coarse.data).toString();
      _pdopLimit.text = Lw001ParamHelpers.uint8(pdop.data).toString();
      _timeBudget.text = Lw001ParamHelpers.bytesToInt(budget.data).toString();
      _extremeMode = Lw001ParamHelpers.uint8(extreme.data) == 1;
      setState(() {});
    });
  }

  bool _isValid() {
    final coarse = int.tryParse(_coarseTimeout.text.trim());
    if (coarse == null || coarse < 1 || coarse > 7620) return false;

    final pdop = int.tryParse(_pdopLimit.text.trim());
    if (pdop == null || pdop < 25 || pdop > 100) return false;

    final budget = int.tryParse(_timeBudget.text.trim());
    if (budget == null || budget < 0 || budget > 76200) return false;

    return true;
  }

  Future<void> _save() async {
    if (!_isValid()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Para error!')),
        );
      }
      return;
    }
    final coarse = int.parse(_coarseTimeout.text.trim());
    final pdop = int.parse(_pdopLimit.text.trim());
    final budget = int.parse(_timeBudget.text.trim());

    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeGpsCoarseTimeout(Lw001ParamHelpers.uint16Bytes(coarse));
      ok = ok && await api.writeGpsPdopLimit([pdop]);
      ok = ok && await api.writeGpsTimeBudget(Lw001ParamHelpers.int32Bytes(budget));
      ok = ok && await api.writeGpsExtremeMode([_extremeMode ? 1 : 0]);
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _coarseTimeout.dispose();
    _pdopLimit.dispose();
    _timeBudget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'GPS Fix',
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
                  label: 'Coarse Timeout',
                  child: SettingsTextField(
                    controller: _coarseTimeout,
                    hint: '1~7620',
                    maxLength: 4,
                    suffix: 's',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'PDOP Limit',
                  child: SettingsTextField(
                    controller: _pdopLimit,
                    hint: '25~100',
                    maxLength: 3,
                    suffix: 'x0.1',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Time Budget',
                  child: SettingsTextField(
                    controller: _timeBudget,
                    hint: '0~76200',
                    maxLength: 5,
                    suffix: 's',
                  ),
                ),
              ],
            ),
          ),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsSwitchRow(
                  label: 'Extreme Mode',
                  value: _extremeMode,
                  onChanged: (value) => setState(() => _extremeMode = value),
                ),
                const SizedBox(height: 6),
                const Text(
                  '*When Extrme Mode is on, the reported GPS data  will be shortened to achieve the maximum transmission distance',
                  style: TextStyle(fontSize: 12, color: Color(0xFF333333)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
