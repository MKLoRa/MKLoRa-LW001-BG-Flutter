import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/theme/device_detail_theme.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/bottom_picker_dialog.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../device_detail_utils.dart';
import 'filter/filter_options_page.dart';

class PosBleFixPage extends StatefulWidget {
  const PosBleFixPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<PosBleFixPage> createState() => _PosBleFixPageState();
}

class _PosBleFixPageState extends State<PosBleFixPage> {
  final _timeout = TextEditingController();
  final _macNumber = TextEditingController();

  var _filterAEnabled = false;
  var _filterBEnabled = false;
  var _relationIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Lw001FilterConditionApi get filterApi =>
      Lw001FilterConditionApi(widget.session.protocol);

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final timeout = await api.readBlePosTimeout();
      final macNumber = await api.readBlePosMacNumber();
      _filterAEnabled = await filterApi.readSwitch(Lw001FilterConditionSlot.a);
      _filterBEnabled = await filterApi.readSwitch(Lw001FilterConditionSlot.b);
      final relation = await api.readFilterRelationship();
      _relationIndex = Lw001ParamHelpers.uint8(relation.data).clamp(0, 1);
      if (!mounted) return;
      _timeout.text = Lw001ParamHelpers.uint8(timeout.data).toString();
      _macNumber.text = Lw001ParamHelpers.uint8(macNumber.data).toString();
      setState(() {});
    });
  }

  Future<void> _reloadFilterStatus() async {
    await runWithBleLoading(context, () async {
      _filterAEnabled = await filterApi.readSwitch(Lw001FilterConditionSlot.a);
      _filterBEnabled = await filterApi.readSwitch(Lw001FilterConditionSlot.b);
      final relation = await widget.session.protocol.readFilterRelationship();
      _relationIndex = Lw001ParamHelpers.uint8(relation.data).clamp(0, 1);
      if (mounted) setState(() {});
    });
  }

  Future<void> _openFilter(Lw001FilterConditionSlot slot) async {
    await pushDetailPage(
      context,
      FilterOptionsPage(session: widget.session, slot: slot),
    );
    if (mounted) await _reloadFilterStatus();
  }

  Future<void> _pickRelation() async {
    if (!_filterAEnabled || !_filterBEnabled) return;
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.filterAbRelation,
      selectedIndex: _relationIndex,
    );
    if (index != null) setState(() => _relationIndex = index);
  }

  Future<void> _save() async {
    final timeout = int.tryParse(_timeout.text.trim());
    final macNum = int.tryParse(_macNumber.text.trim());
    if (timeout == null ||
        timeout < 1 ||
        timeout > 10 ||
        macNum == null ||
        macNum < 1 ||
        macNum > 5) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Para error!')),
        );
      }
      return;
    }
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeBlePosTimeout([timeout]);
      if (ok && _filterAEnabled && _filterBEnabled) {
        ok = await api.writeFilterRelationship([_relationIndex]);
      }
      if (ok) {
        ok = await api.writeBlePosMacNumber([macNum]);
      }
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    _timeout.dispose();
    _macNumber.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final relationEnabled = _filterAEnabled && _filterBEnabled;
    return DetailScaffold(
      title: 'Bluetooth Fix',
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
                  label: 'Positioning Timeout',
                  child: SettingsTextField(
                    controller: _timeout,
                    hint: '1~10',
                    maxLength: 2,
                    suffix: 's',
                  ),
                ),
                const SettingsDivider(),
                SettingsLabelRow(
                  label: 'Number Of MAC',
                  child: SettingsTextField(
                    controller: _macNumber,
                    hint: '1~5',
                    maxLength: 1,
                  ),
                ),
              ],
            ),
          ),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsNavRow(
                  title: 'Filter Condition A',
                  trailing: _filterAEnabled ? 'ON' : 'OFF',
                  onTap: () => _openFilter(Lw001FilterConditionSlot.a),
                ),
                const SettingsDivider(),
                SettingsNavRow(
                  title: 'Filter Condition B',
                  trailing: _filterBEnabled ? 'ON' : 'OFF',
                  onTap: () => _openFilter(Lw001FilterConditionSlot.b),
                ),
                const SettingsDivider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Filter Condition A',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: DeviceDetailTheme.textPrimary,
                          ),
                        ),
                      ),
                      Opacity(
                        opacity: relationEnabled ? 1 : 0.4,
                        child: BlueValueButton(
                          text: Lw001OptionLists.filterAbRelation[_relationIndex],
                          onTap: relationEnabled ? _pickRelation : () {},
                        ),
                      ),
                      const Expanded(
                        child: Text(
                          'Filter Condition B',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: DeviceDetailTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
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
