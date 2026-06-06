import 'package:flutter/material.dart';

import '../../models/ble_device_info.dart';
import '../../viewmodels/ble_scan_view_model.dart';

class DeviceItem extends StatelessWidget {
  final BleDeviceInfo device;
  final VoidCallback onConnect;

  const DeviceItem({super.key, required this.device, required this.onConnect});

  @override
  Widget build(BuildContext context) {
    final name = device.name.isNotEmpty ? device.name : device.id.str;
    final mac = device.macAddress.isNotEmpty ? device.macAddress : 'N/A';
    final txPowerLabel = device.txPowerLevel == null
        ? 'Tx Power:N/AdBm'
        : 'Tx Power:${device.txPowerLevel}dBm';
    final uuid = device.ibeaconUuid.isNotEmpty ? device.ibeaconUuid : 'N/A';
    final measurePowerLabel = device.measurePower == 0
        ? 'N/A'
        : '${device.measurePower}dBm';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Material(
        color: Colors.white,
        elevation: 1,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 52,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.signal_cellular_alt,
                            color: BleScanViewModel.titleBarColor,
                            size: 20,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${device.rssi}dBm',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF666666),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF333333),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'MAC:$mac',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF666666),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (device.connectable)
                      SizedBox(
                        height: 35,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: BleScanViewModel.titleBarColor,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            elevation: 0,
                          ),
                          onPressed: onConnect,
                          child: const Text(
                            'CONNECT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 52,
                      child: Column(
                        children: [
                          Image.asset(
                            'assets/images/ic_battery.png',
                            width: 24,
                            height: 24,
                            fit: BoxFit.contain,
                            color: device.lowPower ? Colors.red : null,
                            colorBlendMode:
                                device.lowPower ? BlendMode.srcIn : null,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            device.lowPower ? 'Low' : 'Full',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF666666),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Text(
                        txPowerLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF666666),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        device.scanIntervalLabel,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF666666),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _InfoRow(label: 'UUID:', value: uuid),
                _InfoRow(label: 'MAJOR:', value: '${device.ibeaconMajor}'),
                _InfoRow(label: 'MINOR:', value: '${device.ibeaconMinor}'),
                _InfoRow(label: 'RSSI@1M:', value: measurePowerLabel),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF666666),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF666666),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
