import '../models/health_record.dart';

/// BLE 手环设备抽象接口
///
/// 定义了与蓝牙手环设备通信的标准契约。每个品牌的手环（华为、小米、
/// Apple Watch 等）需要各自实现此接口，因为各家使用的 GATT Service UUID
/// 和 Characteristic UUID 均为私有协议。
///
/// 当前状态：接口已定义，待接入具体品牌 SDK 后实现。
abstract class BleDeviceInterface {
  /// 检查设备是否可用（蓝牙已开启且设备在范围内）
  Future<bool> isDeviceAvailable();

  /// 连接到指定设备
  /// [deviceId] 为蓝牙 MAC 地址或设备唯一标识符
  Future<void> connect(String deviceId);

  /// 断开连接
  Future<void> disconnect();

  /// 健康数据流，连接成功后持续推送
  Stream<HealthRecord> get healthDataStream;

  /// 开始实时监测（持续读取血压/血糖等数据）
  Future<void> startMonitoring();

  /// 停止实时监测
  Future<void> stopMonitoring();
}


/// BLE 手环接口的 Stub 实现
///
/// 每个方法都标注了要实现它需要补充的条件，方便后续开发定位。
/// 当前全部返回"不可用"/空流，不会崩溃。
class BleDeviceStub implements BleDeviceInterface {
  @override
  Future<bool> isDeviceAvailable() async {
    // --- 缺失条件 ---
    // 1. 需要在 AndroidManifest.xml 中已声明 BLUETOOTH_SCAN 和 BLUETOOTH_CONNECT 权限（Android 12+）
    // 2. 需要运行时请求蓝牙权限（使用 flutter_blue_plus 或 similar 库）
    // 3. 需要检查系统蓝牙是否已开启
    return false;
  }

  @override
  Future<void> connect(String deviceId) async {
    // --- 缺失条件 ---
    // 1. 需要目标手环的蓝牙 MAC 地址或 UUID
    // 2. 需要建立 BLE GATT 连接，需知道：
    //    a. 设备的 GATT Service UUID（各品牌不同，如华为健康服务 UUID = 0000fe95-...）
    //    b. 血压数据的 Characteristic UUID
    //    c. 血糖数据的 Characteristic UUID
    //    d. 体重数据的 Characteristic UUID
    // 3. 需要处理配对/绑定流程（部分设备需要输入 PIN 或确认配对码）
    // 4. 建议使用 flutter_blue_plus 或 flutter_reactive_ble 库封装底层 BLE 操作
    throw UnimplementedError('BLE设备连接未实现：缺少目标设备的 GATT UUID 配置');
  }

  @override
  Future<void> disconnect() async {
    // --- 缺失条件 ---
    // 1. 需要释放 GATT 连接资源
    // 2. 需要取消 Characteristic 的 notify/indicate 订阅
    throw UnimplementedError('BLE设备断开未实现');
  }

  @override
  Stream<HealthRecord> get healthDataStream {
    // --- 缺失条件 ---
    // 1. 需要订阅目标 Characteristic 的 notification
    // 2. 需要将原始字节流解析为血压值（IEEE 11073-20601 标准格式或厂商私有格式）
    //    例如：血压测量通常为 7 字节帧，包含 systolic/diastolic/mean/pulse 等字段
    // 3. 需要将解析结果映射为 HealthRecord（type='bp'/'bs'/'weight'）
    return const Stream.empty();
  }

  @override
  Future<void> startMonitoring() async {
    // --- 缺失条件 ---
    // 1. 需要先成功 connect()
    // 2. 需要向手环发送开始测量指令（部分手环被动测量，不需要此步骤）
    // 3. 需要启用 Characteristic notification 以接收数据推送
    throw UnimplementedError('BLE实时监测未实现：需要先建立GATT连接并订阅数据通知');
  }

  @override
  Future<void> stopMonitoring() async {
    // --- 缺失条件 ---
    // 1. 需要发送停止测量指令（如有）
    // 2. 需要取消 Characteristic notification 订阅，降低功耗
    throw UnimplementedError('BLE停止监测未实现');
  }
}