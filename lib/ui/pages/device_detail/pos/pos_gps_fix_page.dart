import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/bottom_picker_dialog.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';

class PosGpsFixPage extends StatefulWidget {
  const PosGpsFixPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<PosGpsFixPage> createState() => _PosGpsFixPageState();
}

class _PosGpsFixPageState extends State<PosGpsFixPage> {
  final _coldStartTimeout = TextEditingController();
  final _coarseAccMask = TextEditingController();
  final _coarseTimeout = TextEditingController();
  final _fineAccTarget = TextEditingController();
  final _fineTimeout = TextEditingController();
  final _pdopLimit = TextEditingController();
  final _aidingAccuracy = TextEditingController();
  final _aidingTimeout = TextEditingController();
  final _timeBudget = TextEditingController();

  var _autonomousAiding = false;
  var _extremeMode = false;
  var _fixModeIndex = 0;
  var _gpsModelIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final coldStart = await api.readGpsColdStartTimeout();
      final coarseAcc = await api.readGpsCoarseAccuracyMask();
      final coarse = await api.readGpsCoarseTimeout();
      final fineAcc = await api.readGpsFineAccuracyMask();
      final fine = await api.readGpsFineTimeout();
      final pdop = await api.readGpsPdopLimit();
      final aidingEnable = await api.readGpsAutonomousAidingEnable();
      final aidingAcc = await api.readGpsAidingAccuracy();
      final aidingTime = await api.readGpsAidingTimeout();
      final fixMode = await api.readGpsFixMode();
      final model = await api.readGpsModel();
      final budget = await api.readGpsTimeBudget();
      final extreme = await api.readGpsExtremeMode();
      if (!mounted) return;
      _coldStartTimeout.text = Lw001ParamHelpers.uint8(coldStart.data).toString();
      _coarseAccMask.text = Lw001ParamHelpers.uint8(coarseAcc.data).toString();
      _coarseTimeout.text = Lw001ParamHelpers.uint16(coarse.data).toString();
      _fineAccTarget.text = Lw001ParamHelpers.uint8(fineAcc.data).toString();
      _fineTimeout.text = Lw001ParamHelpers.bytesToInt(fine.data).toString();
      _pdopLimit.text = Lw001ParamHelpers.uint8(pdop.data).toString();
      _autonomousAiding = Lw001ParamHelpers.uint8(aidingEnable.data) == 1;
      _aidingAccuracy.text = Lw001ParamHelpers.uint16(aidingAcc.data).toString();
      _aidingTimeout.text = Lw001ParamHelpers.uint16(aidingTime.data).toString();
      _fixModeIndex =
          Lw001ParamHelpers.uint8(fixMode.data).clamp(0, Lw001OptionLists.gpsFixModes.length - 1);
      _gpsModelIndex =
          Lw001ParamHelpers.uint8(model.data).clamp(0, Lw001OptionLists.gpsModels.length - 1);
      _timeBudget.text = Lw001ParamHelpers.bytesToInt(budget.data).toString();
      _extremeMode = Lw001ParamHelpers.uint8(extreme.data) == 1;
      setState(() {});
    });
  }

  bool _isValid() {
    final coldStart = int.tryParse(_coldStartTimeout.text.trim());
    if (coldStart == null || coldStart < 3 || coldStart > 15) return false;

    final coarseAcc = int.tryParse(_coarseAccMask.text.trim());
    if (coarseAcc == null || coarseAcc < 5 || coarseAcc > 100) return false;

    final coarse = int.tryParse(_coarseTimeout.text.trim());
    if (coarse == null || coarse < 1 || coarse > 7620) return false;

    final fineAcc = int.tryParse(_fineAccTarget.text.trim());
    if (fineAcc == null || fineAcc < 5 || fineAcc > 100) return false;

    final fine = int.tryParse(_fineTimeout.text.trim());
    if (fine == null || fine < 0 || fine > 76200) return false;

    final pdop = int.tryParse(_pdopLimit.text.trim());
    if (pdop == null || pdop < 25 || pdop > 100) return false;

    final aidingAcc = int.tryParse(_aidingAccuracy.text.trim());
    if (aidingAcc == null || aidingAcc < 5 || aidingAcc > 1000) return false;

    final aidingTime = int.tryParse(_aidingTimeout.text.trim());
    if (aidingTime == null || aidingTime < 1 || aidingTime > 7620) return false;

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
    final coldStart = int.parse(_coldStartTimeout.text.trim());
    final coarseAcc = int.parse(_coarseAccMask.text.trim());
    final coarse = int.parse(_coarseTimeout.text.trim());
    final fineAcc = int.parse(_fineAccTarget.text.trim());
    final fine = int.parse(_fineTimeout.text.trim());
    final pdop = int.parse(_pdopLimit.text.trim());
    final aidingAcc = int.parse(_aidingAccuracy.text.trim());
    final aidingTime = int.parse(_aidingTimeout.text.trim());
    final budget = int.parse(_timeBudget.text.trim());

    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeGpsColdStartTimeout([coldStart]);
      ok = ok && await api.writeGpsCoarseAccuracyMask([coarseAcc]);
      ok = ok && await api.writeGpsCoarseTimeout(Lw001ParamHelpers.uint16Bytes(coarse));
      ok = ok && await api.writeGpsFineAccuracyMask([fineAcc]);
      ok = ok && await api.writeGpsFineTimeout(Lw001ParamHelpers.int32Bytes(fine));
      ok = ok && await api.writeGpsPdopLimit([pdop]);
      ok = ok && await api.writeGpsAutonomousAidingEnable([_autonomousAiding ? 1 : 0]);
      ok = ok && await api.writeGpsAidingAccuracy(Lw001ParamHelpers.uint16Bytes(aidingAcc));
      ok = ok && await api.writeGpsAidingTimeout(Lw001ParamHelpers.uint16Bytes(aidingTime));
      ok = ok && await api.writeGpsFixMode([_fixModeIndex]);
      ok = ok && await api.writeGpsModel([_gpsModelIndex]);
      ok = ok && await api.writeGpsTimeBudget(Lw001ParamHelpers.int32Bytes(budget));
      ok = ok && await api.writeGpsExtremeMode([_extremeMode ? 1 : 0]);
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _coldStartTimeout.dispose();
    _coarseAccMask.dispose();
    _coarseTimeout.dispose();
    _fineAccTarget.dispose();
    _fineTimeout.dispose();
    _pdopLimit.dispose();
    _aidingAccuracy.dispose();
    _aidingTimeout.dispose();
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
                  label: 'Cold Start Timeout',
                  child: SettingsTextField(
                    controller: _coldStartTimeout,
                    hint: '3~15',
                    maxLength: 2,
                    suffix: 'Mins',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Coarse Accuracy Mask',
                  child: SettingsTextField(
                    controller: _coarseAccMask,
                    hint: '5~100',
                    maxLength: 3,
                    suffix: 'm',
                  ),
                ),
                const SettingsDivider(),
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
                  label: 'Fine Accuracy Target',
                  child: SettingsTextField(
                    controller: _fineAccTarget,
                    hint: '5~100',
                    maxLength: 3,
                    suffix: 'm',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Fine Timeout',
                  child: SettingsTextField(
                    controller: _fineTimeout,
                    hint: '0~76200',
                    maxLength: 5,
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
              ],
            ),
          ),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsSwitchRow(
                  label: 'Autonomous Aiding',
                  value: _autonomousAiding,
                  onChanged: (value) => setState(() => _autonomousAiding = value),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Aiding Accuracy',
                  child: SettingsTextField(
                    controller: _aidingAccuracy,
                    hint: '5~1000',
                    maxLength: 4,
                    suffix: 'm',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Aiding Timeout',
                  child: SettingsTextField(
                    controller: _aidingTimeout,
                    hint: '1~7620',
                    maxLength: 4,
                    suffix: 's',
                  ),
                ),
              ],
            ),
          ),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Fix Mode',
              child: BlueValueButton(
                text: Lw001OptionLists.gpsFixModes[_fixModeIndex],
                onTap: () async {
                  final index = await showBottomPicker(
                    context: context,
                    options: Lw001OptionLists.gpsFixModes,
                    selectedIndex: _fixModeIndex,
                  );
                  if (index != null) setState(() => _fixModeIndex = index);
                },
              ),
            ),
          ),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'GPS Model',
              child: BlueValueButton(
                text: Lw001OptionLists.gpsModels[_gpsModelIndex],
                onTap: () async {
                  final index = await showBottomPicker(
                    context: context,
                    options: Lw001OptionLists.gpsModels,
                    selectedIndex: _gpsModelIndex,
                  );
                  if (index != null) setState(() => _gpsModelIndex = index);
                },
              ),
            ),
          ),
          SettingsCard(
            child: SettingsLabelRow(
              label: 'Time Budget',
              child: SettingsTextField(
                controller: _timeBudget,
                hint: '0~76200',
                maxLength: 5,
                suffix: 's',
              ),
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
