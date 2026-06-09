import 'package:flutter/material.dart';

import '../../../../../ble/lw001_data_codec.dart';
import '../../../../../ble/lw001_device_session.dart';
import '../../../../../ble/lw001_param_helpers.dart';
import '../../../../../ble/lw001_protocol_named_api.dart';
import '../../../../../ui/theme/device_detail_theme.dart';
import '../../../../../ui/widgets/ble_loading_overlay.dart';
import '../../../../../ui/widgets/device_detail/settings_widgets.dart';

/// Selftest Interface — aligned with native [SelfTestActivity].
class SelfTestPage extends StatefulWidget {
  const SelfTestPage({super.key, required this.session});
  final Lw001DeviceSession session;

  @override
  State<SelfTestPage> createState() => _SelfTestPageState();
}

class _SelfTestPageState extends State<SelfTestPage> {
  var _selftestOk = false;
  var _flashFail = false;
  var _axisFail = false;
  var _wifiFail = false;
  var _gpsFail = false;
  int? _pcbaStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await runWithBleLoading(context, () async {
      final api = widget.session.protocol;
      final results = await Future.wait([
        api.readSelftestStatus(),
        api.readPcbaStatus(),
      ]);
      if (!mounted) return;
      final selftest = Lw001DataCodec.decodeSelftestStatus(
        Lw001ParamHelpers.uint8(results[0].data),
      );
      setState(() {
        _selftestOk = selftest['ok']!;
        _flashFail = selftest['flashFail']!;
        _axisFail = selftest['axisFail']!;
        _wifiFail = selftest['wifiFail']!;
        _gpsFail = selftest['gpsFail']!;
        _pcbaStatus = Lw001ParamHelpers.uint8(results[1].data);
      });
    });
  }

  Widget _failureCode(String code) {
    return Text(
      code,
      style: const TextStyle(
        fontSize: 15,
        color: DeviceDetailTheme.textPrimary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DetailScaffold(
      title: 'Selftest Interface',
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Selftest Status:',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: DeviceDetailTheme.textPrimary,
                      ),
                    ),
                    if (_selftestOk) ...[
                      const SizedBox(width: 20),
                      _failureCode('0'),
                    ],
                  ],
                ),
                if (!_selftestOk)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        if (_flashFail) _failureCode('1'),
                        if (_axisFail) ...[
                          if (_flashFail) const SizedBox(width: 24),
                          _failureCode('2'),
                        ],
                        if (_wifiFail) ...[
                          if (_flashFail || _axisFail) const SizedBox(width: 24),
                          _failureCode('3'),
                        ],
                        if (_gpsFail) ...[
                          if (_flashFail || _axisFail || _wifiFail) const SizedBox(width: 24),
                          _failureCode('4'),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SettingsCard(
            child: Row(
              children: [
                const Text(
                  'PCBA Status:',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: DeviceDetailTheme.textPrimary,
                  ),
                ),
                const SizedBox(width: 20),
                Text(
                  _pcbaStatus?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 15,
                    color: DeviceDetailTheme.textPrimary,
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
