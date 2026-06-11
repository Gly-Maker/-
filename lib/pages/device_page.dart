import 'dart:io';
import 'package:flutter/material.dart';
import '../services/device_sync_service.dart';

class DevicePage extends StatefulWidget {
  const DevicePage({super.key});

  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage> {
  final DeviceSyncService _sync = DeviceSyncService();
  String? _lastSyncTime;

  @override
  void initState() {
    super.initState();
    _loadSyncTime();
  }

  Future<void> _loadSyncTime() async {
    final t = await _sync.getLastSyncTime();
    if (mounted) setState(() => _lastSyncTime = t);
  }

  Future<void> _manualSync() async {
    final result = await _sync.syncFromDevice();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message, style: const TextStyle(fontSize: 18)),
          backgroundColor: result.success ? Colors.green : Colors.orange,
        ),
      );
      await _loadSyncTime();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设备管理', style: TextStyle(fontSize: 24)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildHealthConnectCard(),
            const SizedBox(height: 16),
            _buildBleCard(),
            const SizedBox(height: 16),
            _buildIosCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildHealthConnectCard() {
    final available = _sync.isAvailable;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: available ? Colors.green[50] : Colors.grey[100],
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    available ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                    color: available ? Colors.green : Colors.grey[400],
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Health Connect', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: available ? Colors.green[700] : Colors.grey[700])),
                      Text(available ? '已启用 · Android' : '不可用', style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: available ? Colors.green[50]! : Colors.orange[50]!,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    available ? '已就绪' : '待配置',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: available ? Colors.green[700] : Colors.orange[700]),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 10),
            _infoRow('自动采集', '血压、血糖、体重'),
            _infoRow('同步频率', '每30分钟自动同步'),
            _infoRow('数据来源', '手环 → 厂商App → Health Connect → 本App'),
            if (available) ...[
              const SizedBox(height: 12),
              _infoRow('上次同步', _lastSyncTime != null ? _formatTime(_lastSyncTime!) : '尚未同步'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: _manualSync,
                  icon: const Icon(Icons.sync),
                  label: const Text('立即同步', style: TextStyle(fontSize: 16)),
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 20, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('需 Android 14+ 或安装 Health Connect App，已在 AndroidManifest 中配置权限', style: TextStyle(fontSize: 14, color: Colors.blue)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBleCard() {
    final hasBle = _sync.hasBleDevice;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.watch, color: Colors.orange[700], size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('蓝牙手环直连', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      Text(hasBle ? '已连接' : '待连接', style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.orange[50]!,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text('缺硬件', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.orange)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.orange[50],
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.orange[100]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('已完成工作', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  _bulletItem('BleDeviceInterface 抽象接口已定义（lib/services/ble_device_interface.dart）'),
                  _bulletItem('BleDeviceStub 已实现，每个方法标注具体缺失条件'),
                  _bulletItem('DeviceSyncService 已预留 setBleDevice() 接入点'),
                  _bulletItem('AndroidManifest 已配置 BLUETOOTH_SCAN / BLUETOOTH_CONNECT 权限'),
                  _bulletItem('数据流已打通：BLE → StorageService → AlertService'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red[100]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('缺失条件', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red[700])),
                  const SizedBox(height: 8),
                  _bulletItem('目标手环的 GATT Service UUID（各品牌私有协议）'),
                  _bulletItem('血压/血糖/体重对应的 Characteristic UUID'),
                  _bulletItem('数据帧解析格式（IEEE 11073-20601 或厂商私有）'),
                  _bulletItem('蓝牙配对/绑定流程'),
                  _bulletItem('蓝牙真机测试环境'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIosCard() {
    final isIos = Platform.isIOS;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.phone_iphone, color: Colors.grey[400], size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Apple HealthKit', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey[isIos ? 700 : 500])),
                      Text(isIos ? 'iOS 设备' : '需 iOS 设备', style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey[100]!,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isIos ? '已就绪' : '不可用',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey[isIos ? 700 : 500]),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 10),
            _infoRow('平台', 'iOS（Apple HealthKit）'),
            _infoRow('状态', isIos ? '当前设备支持' : '当前为 Android 设备，iOS 端待部署'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 20, color: Colors.blue[700]),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('iOS 端需在 Xcode 中开启 HealthKit capability 并配置 Info.plist 权限声明，需要 Mac + iPhone 真机', style: TextStyle(fontSize: 14, color: Colors.blue)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text('$label：', style: TextStyle(fontSize: 15, color: Colors.grey[600])),
          Flexible(child: Text(value, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }

  Widget _bulletItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('  • ', style: TextStyle(fontSize: 14)),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  String _formatTime(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }
}