import 'package:flutter/material.dart';

import '../../../../../../ble/lw001.dart';
import '../../../../../../ui/theme/device_detail_theme.dart';
import '../../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../../ui/widgets/device_detail/bottom_picker_dialog.dart';
import '../../../../../../ui/widgets/device_detail/settings_widgets.dart';
import '../../device_detail_utils.dart';

class TimeSegmentedModePage extends StatefulWidget {
  const TimeSegmentedModePage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<TimeSegmentedModePage> createState() => _TimeSegmentedModePageState();
}

class _TimeSegmentedModePageState extends State<TimeSegmentedModePage> {
  int _strategyIndex = 0;
  final List<_TimePeriodEditor> _periods = [];

  static List<String> _hours() => List.generate(25, (i) => i.toString().padLeft(2, '0'));
  static List<String> _mins() => List.generate(60, (i) => i.toString().padLeft(2, '0'));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final strategy = await api.readTimePeriodicModePosStrategy();
      final points = await api.readTimePeriodicModeReportTimePoint();
      if (!mounted) return;
      final strategyValue = Lw001ParamHelpers.uint8(strategy.data);
      _strategyIndex = (strategyValue - 1).clamp(0, Lw001OptionLists.posStrategy8.length - 1);
      _periods
        ..clear()
        ..addAll(
          Lw001DataCodec.decodeTimeSegments(points.data).map(_TimePeriodEditor.fromSegment),
        );
      setState(() {});
    });
  }

  void _addPeriod() {
    if (_periods.length >= 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can set up to 4 time points!')),
      );
      return;
    }
    setState(() => _periods.add(_TimePeriodEditor.empty(defaultInterval: 600)));
  }

  void _removePeriod(int index) {
    setState(() {
      _periods.removeAt(index).dispose();
    });
  }

  Future<void> _pickStrategy() async {
    final index = await showBottomPicker(
      context: context,
      options: Lw001OptionLists.posStrategy8,
      selectedIndex: _strategyIndex,
    );
    if (index != null) setState(() => _strategyIndex = index);
  }

  Future<void> _pickHour(int periodIndex, {required bool isStart}) async {
    final period = _periods[periodIndex];
    final current = isStart ? period.startHour : period.endHour;
    final selected = await showBottomPicker(
      context: context,
      options: _hours(),
      selectedIndex: current,
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (isStart) {
        period.startHour = selected;
      } else {
        period.endHour = selected;
      }
    });
  }

  Future<void> _pickMinute(int periodIndex, {required bool isStart}) async {
    final period = _periods[periodIndex];
    final current = isStart ? period.startMinute : period.endMinute;
    final selected = await showBottomPicker(
      context: context,
      options: _mins(),
      selectedIndex: current,
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (isStart) {
        period.startMinute = selected;
      } else {
        period.endMinute = selected;
      }
    });
  }

  int _validate() {
    for (final period in _periods) {
      final interval = int.tryParse(period.intervalController.text.trim());
      if (interval == null || interval < 30 || interval > 86400) return 1;
      period.reportInterval = interval;
    }
    for (final period in _periods) {
      final start = period.startMinutes;
      final end = period.endMinutes;
      if (start > 1440 || end > 1440) return 1;
    }
    for (final period in _periods) {
      if (period.startMinutes >= period.endMinutes) return 2;
    }
    for (var i = 0; i < _periods.length; i++) {
      for (var j = i + 1; j < _periods.length; j++) {
        final a = _periods[i];
        final b = _periods[j];
        if (a.startMinutes < b.endMinutes && b.startMinutes < a.endMinutes) {
          return 3;
        }
      }
    }
    return 0;
  }

  Future<void> _save() async {
    final code = _validate();
    if (code == 1) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Para error!')),
        );
      }
      return;
    }
    if (code == 2) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The start time must be earlier than the end time!')),
        );
      }
      return;
    }
    if (code == 3) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time ranges cannot overlap!')),
        );
      }
      return;
    }

    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      var ok = await api.writeTimePeriodicModePosStrategy([_strategyIndex + 1]);
      ok = ok &&
          await api.writeTimePeriodicModeReportTimePoint(
            Lw001DataCodec.encodeTimeSegments(_periods.map((p) => p.toSegment()).toList()),
          );
      if (mounted) await saveWithToast(context, () async => ok);
    });
  }

  @override
  void dispose() {
    for (final period in _periods) {
      period.dispose();
    }
    super.dispose();
  }

  Widget _buildPeriodItem(BuildContext context, int index) {
    final period = _periods[index];
    final fieldWidth = (MediaQuery.sizeOf(context).width - 40) * 0.35;

    return Dismissible(
      key: ValueKey(period.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _removePeriod(index),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Time Period ${index + 1}',
              style: const TextStyle(
                fontSize: 15,
                color: DeviceDetailTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                BlueValueButton(
                  text: _hours()[period.startHour],
                  onTap: () => _pickHour(index, isStart: true),
                ),
                const SizedBox(width: 10),
                BlueValueButton(
                  text: _mins()[period.startMinute],
                  onTap: () => _pickMinute(index, isStart: true),
                ),
                const Expanded(
                  child: Center(
                    child: Text(
                      'to',
                      style: TextStyle(
                        fontSize: 15,
                        color: DeviceDetailTheme.textPrimary,
                      ),
                    ),
                  ),
                ),
                BlueValueButton(
                  text: _hours()[period.endHour],
                  onTap: () => _pickHour(index, isStart: false),
                ),
                const SizedBox(width: 10),
                BlueValueButton(
                  text: _mins()[period.endMinute],
                  onTap: () => _pickMinute(index, isStart: false),
                ),
              ],
            ),
            const SizedBox(height: 5),
            SettingsLabelRow(
              label: 'Report Interval ${index + 1}',
              child: SettingsTextField(
                controller: period.intervalController,
                hint: '30~86400',
                maxLength: 5,
                width: fieldWidth,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Time-Segmented Mode',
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
                  label: 'Positioning Strategy',
                  child: BlueValueButton(
                    text: Lw001OptionLists.posStrategy8[_strategyIndex],
                    onTap: _pickStrategy,
                  ),
                ),
                const SettingsDivider(),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Time Period Setting',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: DeviceDetailTheme.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      padding: const EdgeInsets.all(12),
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.add, color: DeviceDetailTheme.textPrimary),
                      onPressed: _addPeriod,
                    ),
                  ],
                ),
                const Text(
                  '*Swipe your finger from right to left on the screen to delete the time period.',
                  style: TextStyle(fontSize: 13, color: DeviceDetailTheme.textPrimary),
                ),
                for (var i = 0; i < _periods.length; i++) _buildPeriodItem(context, i),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimePeriodEditor {
  _TimePeriodEditor({
    required this.id,
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
    required this.reportInterval,
    required this.intervalController,
  });

  final int id;
  int startHour;
  int startMinute;
  int endHour;
  int endMinute;
  int reportInterval;
  final TextEditingController intervalController;

  static var _nextId = 0;

  factory _TimePeriodEditor.empty({required int defaultInterval}) {
    final controller = TextEditingController(text: defaultInterval.toString());
    return _TimePeriodEditor(
      id: _nextId++,
      startHour: 0,
      startMinute: 0,
      endHour: 0,
      endMinute: 0,
      reportInterval: defaultInterval,
      intervalController: controller,
    );
  }

  factory _TimePeriodEditor.fromSegment(Lw001TimeSegment segment) {
    final controller = TextEditingController(text: segment.reportInterval.toString());
    return _TimePeriodEditor(
      id: _nextId++,
      startHour: segment.startHour,
      startMinute: segment.startMinute,
      endHour: segment.endHour,
      endMinute: segment.endMinute,
      reportInterval: segment.reportInterval,
      intervalController: controller,
    );
  }

  int get startMinutes => startHour * 60 + startMinute;
  int get endMinutes => endHour * 60 + endMinute;

  Lw001TimeSegment toSegment() => Lw001TimeSegment(
        startHour: startHour,
        startMinute: startMinute,
        endHour: endHour,
        endMinute: endMinute,
        reportInterval: reportInterval,
      );

  void dispose() => intervalController.dispose();
}
