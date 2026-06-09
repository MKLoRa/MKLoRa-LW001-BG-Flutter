import 'package:flutter/material.dart';

import '../../../../../ble/lw001.dart';
import '../../../../../ui/theme/device_detail_theme.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../../device_detail_utils.dart';

class FilterOptionsPage extends StatefulWidget {
  const FilterOptionsPage({
    super.key,
    required this.session,
    required this.slot,
  });

  final Lw001DeviceSession session;
  final Lw001FilterConditionSlot slot;

  @override
  State<FilterOptionsPage> createState() => _FilterOptionsPageState();
}

class _FilterOptionsPageState extends State<FilterOptionsPage> {
  late final Lw001FilterConditionApi _filterApi =
      Lw001FilterConditionApi(widget.session.protocol);

  var _conditionEnabled = false;
  double _rssi = -127;

  var _macEnabled = false;
  var _macWhitelist = false;
  final _mac = TextEditingController();

  var _nameEnabled = false;
  var _nameWhitelist = false;
  final _advName = TextEditingController();

  var _uuidEnabled = false;
  var _uuidWhitelist = false;
  final _uuid = TextEditingController();

  var _majorEnabled = false;
  var _majorWhitelist = false;
  final _majorMin = TextEditingController();
  final _majorMax = TextEditingController();

  var _minorEnabled = false;
  var _minorWhitelist = false;
  final _minorMin = TextEditingController();
  final _minorMax = TextEditingController();

  var _rawEnabled = false;
  var _rawWhitelist = false;
  final List<_RawRuleEditor> _rawRuleEditors = [];

  String get _label => Lw001FilterConditionApi.label(widget.slot);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final slot = widget.slot;
      _conditionEnabled = await _filterApi.readSwitch(slot);
      _rssi = (await _filterApi.readRssi(slot)).toDouble();
      final mac = await _filterApi.readMac(slot);
      _macEnabled = mac.enabled;
      _macWhitelist = mac.whitelist;
      _mac.text = mac.value;
      final name = await _filterApi.readAdvName(slot);
      _nameEnabled = name.enabled;
      _nameWhitelist = name.whitelist;
      _advName.text = name.value;
      final uuid = await _filterApi.readUuid(slot);
      _uuidEnabled = uuid.enabled;
      _uuidWhitelist = uuid.whitelist;
      _uuid.text = uuid.value;
      final major = await _filterApi.readMajor(slot);
      _majorEnabled = major.enabled;
      _majorWhitelist = major.whitelist;
      _majorMin.text = major.min.toString();
      _majorMax.text = major.max.toString();
      final minor = await _filterApi.readMinor(slot);
      _minorEnabled = minor.enabled;
      _minorWhitelist = minor.whitelist;
      _minorMin.text = minor.min.toString();
      _minorMax.text = minor.max.toString();
      final raw = await _filterApi.readRawData(slot);
      _rawEnabled = raw.enabled;
      _rawWhitelist = raw.whitelist;
      for (final editor in _rawRuleEditors) {
        editor.dispose();
      }
      _rawRuleEditors
        ..clear()
        ..addAll(raw.rules.map(_RawRuleEditor.fromRule));
      if (mounted) setState(() {});
    });
  }

  bool _validate() {
    if (_macEnabled) {
      final mac = _mac.text.trim();
      if (mac.isEmpty || mac.length.isOdd) return false;
    }
    if (_nameEnabled && _advName.text.trim().isEmpty) return false;
    if (_uuidEnabled) {
      final uuid = _uuid.text.trim();
      if (uuid.isEmpty || uuid.length.isOdd) return false;
    }
    if (_majorEnabled) {
      final min = int.tryParse(_majorMin.text.trim());
      final max = int.tryParse(_majorMax.text.trim());
      if (min == null || max == null || min > 65535 || max > 65535 || min > max) {
        return false;
      }
    }
    if (_minorEnabled) {
      final min = int.tryParse(_minorMin.text.trim());
      final max = int.tryParse(_minorMax.text.trim());
      if (min == null || max == null || min > 65535 || max > 65535 || min > max) {
        return false;
      }
    }
    if (_rawEnabled &&
        !Lw001FilterPayloadCodec.validateRawDataRules(
          _rawRuleEditors.map((e) => e.toRule()).toList(),
        )) {
      return false;
    }
    return true;
  }

  Future<void> _save() async {
    if (!_validate()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Para error!')));
      }
      return;
    }
    await runWithBleLoading(context, () async {
      final slot = widget.slot;
      final writes = <Future<bool> Function()>[
        () => _filterApi.writeRssi(slot, _rssi.round()),
        () => _filterApi.writeMac(
              slot,
              enabled: _macEnabled,
              whitelist: _macWhitelist,
              mac: _mac.text.trim(),
            ),
        () => _filterApi.writeAdvName(
              slot,
              enabled: _nameEnabled,
              whitelist: _nameWhitelist,
              name: _advName.text.trim(),
            ),
        () => _filterApi.writeUuid(
              slot,
              enabled: _uuidEnabled,
              whitelist: _uuidWhitelist,
              uuid: _uuid.text.trim(),
            ),
        () => _filterApi.writeMajor(
              slot,
              enabled: _majorEnabled,
              whitelist: _majorWhitelist,
              min: _majorEnabled ? int.parse(_majorMin.text.trim()) : 0,
              max: _majorEnabled ? int.parse(_majorMax.text.trim()) : 0,
            ),
        () => _filterApi.writeMinor(
              slot,
              enabled: _minorEnabled,
              whitelist: _minorWhitelist,
              min: _minorEnabled ? int.parse(_minorMin.text.trim()) : 0,
              max: _minorEnabled ? int.parse(_minorMax.text.trim()) : 0,
            ),
        () => _filterApi.writeRawData(
              slot,
              enabled: _rawEnabled,
              whitelist: _rawWhitelist,
              rules: _rawRuleEditors.map((e) => e.toRule()).toList(),
            ),
        () => _filterApi.writeSwitch(slot, _conditionEnabled),
      ];
      var ok = true;
      for (final write in writes) {
        if (!widget.session.client.isConnected) {
          ok = false;
          break;
        }
        if (!await write()) {
          ok = false;
          break;
        }
      }
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  void _addRawRule() {
    if (_rawRuleEditors.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can set up to 5 filters!')),
      );
      return;
    }
    setState(() => _rawRuleEditors.add(_RawRuleEditor.fromRule(Lw001RawDataFilterRule())));
  }

  void _removeRawRule() {
    if (_rawRuleEditors.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There are currently no filters to delete')),
      );
      return;
    }
    setState(() => _rawRuleEditors.removeLast().dispose());
  }

  @override
  void dispose() {
    _mac.dispose();
    _advName.dispose();
    _uuid.dispose();
    _majorMin.dispose();
    _majorMax.dispose();
    _minorMin.dispose();
    _minorMax.dispose();
    for (final editor in _rawRuleEditors) {
      editor.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: Lw001FilterConditionApi.title(widget.slot),
      showSave: true,
      onSave: _save,
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text(
                      'RSSI Filter',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: DeviceDetailTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 15),
                    const Text(
                      '(-127dBm~0dBm)',
                      style: TextStyle(fontSize: 12, color: DeviceDetailTheme.textSecondary),
                    ),
                    const Spacer(),
                    Text(
                      '${_rssi.round()}dBm',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: DeviceDetailTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: (_rssi + 127).clamp(0, 127),
                  min: 0,
                  max: 127,
                  activeColor: DeviceDetailTheme.primary,
                  onChanged: (v) => setState(() => _rssi = v - 127),
                ),
                Text(
                  '*The device will uplink valid ADV data with RSSI no less than ${_rssi.round()}dBm.',
                  style: const TextStyle(fontSize: 12, color: DeviceDetailTheme.textPrimary),
                ),
              ],
            ),
          ),
          _stringFilterCard(
            title: 'Filter by MAC Address',
            enabled: _macEnabled,
            whitelist: _macWhitelist,
            onEnabledChanged: (v) => setState(() => _macEnabled = v),
            onWhitelistChanged: (v) => setState(() => _macWhitelist = v),
            field: SettingsHexField(controller: _mac, hint: '1~6 Bytes', maxLength: 12),
          ),
          _stringFilterCard(
            title: 'Filter by ADV Name',
            enabled: _nameEnabled,
            whitelist: _nameWhitelist,
            onEnabledChanged: (v) => setState(() => _nameEnabled = v),
            onWhitelistChanged: (v) => setState(() => _nameWhitelist = v),
            field: SettingsTextField(controller: _advName, hint: '1~29 Characters', maxLength: 29),
          ),
          _stringFilterCard(
            title: 'Filter by iBeacon Proximity UUID',
            enabled: _uuidEnabled,
            whitelist: _uuidWhitelist,
            onEnabledChanged: (v) => setState(() => _uuidEnabled = v),
            onWhitelistChanged: (v) => setState(() => _uuidWhitelist = v),
            field: SettingsHexField(controller: _uuid, hint: '1~16 Bytes', maxLength: 32),
          ),
          _rangeFilterCard(
            title: 'Filter by iBeacon Major',
            enabled: _majorEnabled,
            whitelist: _majorWhitelist,
            onEnabledChanged: (v) => setState(() => _majorEnabled = v),
            onWhitelistChanged: (v) => setState(() => _majorWhitelist = v),
            minController: _majorMin,
            maxController: _majorMax,
          ),
          _rangeFilterCard(
            title: 'Filter by iBeacon Minor',
            enabled: _minorEnabled,
            whitelist: _minorWhitelist,
            onEnabledChanged: (v) => setState(() => _minorEnabled = v),
            onWhitelistChanged: (v) => setState(() => _minorWhitelist = v),
            minController: _minorMin,
            maxController: _minorMax,
          ),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsSwitchRow(
                  label: 'Filter by Raw ADV Data',
                  value: _rawEnabled,
                  onChanged: (v) => setState(() => _rawEnabled = v),
                ),
                if (_rawEnabled) ...[
                  SettingsSwitchRow(
                    label: 'Whitelist',
                    value: _rawWhitelist,
                    onChanged: (v) => setState(() => _rawWhitelist = v),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(onPressed: _addRawRule, child: const Text('Add')),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(onPressed: _removeRawRule, child: const Text('Delete')),
                      ),
                    ],
                  ),
                  for (var i = 0; i < _rawRuleEditors.length; i++) ...[
                    const SettingsDivider(),
                    SettingsLabelRow(
                      label: 'Data Type',
                      child: SettingsTextField(
                        controller: _rawRuleEditors[i].dataType,
                        hint: 'Hex',
                        maxLength: 2,
                      ),
                    ),
                    SettingsLabelRow(
                      label: 'Min',
                      child: SettingsTextField(
                        controller: _rawRuleEditors[i].min,
                        hint: '0~62',
                        maxLength: 2,
                      ),
                    ),
                    SettingsLabelRow(
                      label: 'Max',
                      child: SettingsTextField(
                        controller: _rawRuleEditors[i].max,
                        hint: '0~62',
                        maxLength: 2,
                      ),
                    ),
                    SettingsLabelRow(
                      label: 'Raw Data',
                      child: Expanded(
                        child: SettingsHexField(
                          controller: _rawRuleEditors[i].rawData,
                          hint: 'Hex',
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SettingsSwitchRow(
                  label: Lw001FilterConditionApi.title(widget.slot),
                  value: _conditionEnabled,
                  onChanged: (v) => setState(() => _conditionEnabled = v),
                ),
                Text(
                  '*Turn on the Filter Condition $_label, all filtration of this page will take effect. '
                  'Turn off the Filter Condition $_label, all filtration of this page will not take effect.',
                  style: const TextStyle(fontSize: 12, color: DeviceDetailTheme.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stringFilterCard({
    required String title,
    required bool enabled,
    required bool whitelist,
    required ValueChanged<bool> onEnabledChanged,
    required ValueChanged<bool> onWhitelistChanged,
    required Widget field,
  }) {
    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsSwitchRow(label: title, value: enabled, onChanged: onEnabledChanged),
          if (enabled) ...[
            SettingsSwitchRow(label: 'Whitelist', value: whitelist, onChanged: onWhitelistChanged),
            field,
          ],
        ],
      ),
    );
  }

  Widget _rangeFilterCard({
    required String title,
    required bool enabled,
    required bool whitelist,
    required ValueChanged<bool> onEnabledChanged,
    required ValueChanged<bool> onWhitelistChanged,
    required TextEditingController minController,
    required TextEditingController maxController,
  }) {
    return SettingsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsSwitchRow(label: title, value: enabled, onChanged: onEnabledChanged),
          if (enabled) ...[
            SettingsSwitchRow(label: 'Whitelist', value: whitelist, onChanged: onWhitelistChanged),
            Row(
              children: [
                const Text('From'),
                const SizedBox(width: 12),
                Expanded(
                  child: SettingsTextField(
                    controller: minController,
                    hint: '0~65535',
                    maxLength: 5,
                  ),
                ),
                const SizedBox(width: 12),
                const Text('To'),
                const SizedBox(width: 12),
                Expanded(
                  child: SettingsTextField(
                    controller: maxController,
                    hint: '0~65535',
                    maxLength: 5,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RawRuleEditor {
  _RawRuleEditor.fromRule(Lw001RawDataFilterRule rule)
      : dataType = TextEditingController(text: rule.dataTypeHex),
        min = TextEditingController(text: '${rule.min}'),
        max = TextEditingController(text: '${rule.max}'),
        rawData = TextEditingController(text: rule.rawDataHex);

  final TextEditingController dataType;
  final TextEditingController min;
  final TextEditingController max;
  final TextEditingController rawData;

  Lw001RawDataFilterRule toRule() => Lw001RawDataFilterRule(
        dataTypeHex: dataType.text.trim().toUpperCase(),
        min: int.tryParse(min.text.trim()) ?? 0,
        max: int.tryParse(max.text.trim()) ?? 0,
        rawDataHex: rawData.text.trim().toUpperCase(),
      );

  void dispose() {
    dataType.dispose();
    min.dispose();
    max.dispose();
    rawData.dispose();
  }
}
