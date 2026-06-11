import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/health_record.dart';

class ExportService {
  static final ExportService _instance = ExportService._internal();
  factory ExportService() => _instance;
  ExportService._internal();

  /// 导出文字健康报告，直接分享
  Future<void> exportTextReport(List<HealthRecord> records) async {
    if (records.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('profile_name') ?? '用户';
    final age = prefs.getString('profile_age') ?? '未填写';
    final now = DateTime.now();

    final last30 = records
        .where((r) => r.recordTime.isAfter(now.subtract(const Duration(days: 30))))
        .toList();

    final buf = StringBuffer();
    buf.writeln('═══════════════════════════');
    buf.writeln('  健康数据报告');
    buf.writeln('═══════════════════════════');
    buf.writeln('姓名：$name    年龄：$age');
    buf.writeln('生成时间：${_formatDt(now)}');
    buf.writeln('总记录数：${records.length} 条（近30天 ${last30.length} 条）');
    buf.writeln('');

    for (final type in ['bp', 'bs', 'weight']) {
      final typed = last30.where((r) => r.type == type).toList();
      if (typed.isEmpty) continue;
      typed.sort((a, b) => a.recordTime.compareTo(b.recordTime));

      final typeName = {'bp': '血压', 'bs': '血糖', 'weight': '体重'}[type]!;
      final unit = {'bp': 'mmHg', 'bs': 'mmol/L', 'weight': 'kg'}[type]!;

      buf.writeln('── $typeName ──');
      buf.writeln('记录次数：${typed.length}');

      if (type == 'bp') {
        final sysVals = typed.map((r) => r.value1).toList();
        final diaVals = typed.where((r) => r.value2 != null).map((r) => r.value2!).toList();
        buf.writeln('收缩压：${_avg(sysVals).toInt()} ~ ${sysVals.reduce((a, b) => a > b ? a : b).toInt()}');
        buf.writeln('舒张压：${diaVals.isNotEmpty ? _avg(diaVals).toInt() : "--"} ~ ${diaVals.isNotEmpty ? diaVals.reduce((a, b) => a > b ? a : b).toInt() : "--"}');

        buf.writeln('最近记录：');
        for (final r in typed.take(5)) {
          buf.writeln('  ${_formatDt(r.recordTime)}  ${r.value1.toInt()}/${r.value2?.toInt() ?? "--"} $unit');
        }
      } else {
        final vals = typed.map((r) => r.value1).toList();
        buf.writeln('平均值：${_avg(vals).toStringAsFixed(1)} $unit');
        buf.writeln('最高：${vals.reduce((a, b) => a > b ? a : b).toStringAsFixed(1)} $unit');
        buf.writeln('最低：${vals.reduce((a, b) => a < b ? a : b).toStringAsFixed(1)} $unit');

        buf.writeln('最近记录：');
        for (final r in typed.take(5)) {
          buf.writeln('  ${_formatDt(r.recordTime)}  ${r.value1} $unit');
        }
      }
      buf.writeln('');
    }

    buf.writeln('───────────────────────────');
    buf.writeln('由健康管家 App 生成');

    await Share.share(buf.toString(), subject: '$name 的健康数据报告');
  }

  /// 导出 CSV 文件，用于医生分析
  Future<void> exportCsv(List<HealthRecord> records) async {
    if (records.isEmpty) return;

    final sorted = List<HealthRecord>.from(records)
      ..sort((a, b) => a.recordTime.compareTo(b.recordTime));

    final buf = StringBuffer();
    buf.writeln('日期,时间,类型,主值,副值,单位,备注');

    for (final r in sorted) {
      final typeName = {'bp': '血压', 'bs': '血糖', 'weight': '体重'}[r.type] ?? r.type;
      final date = r.recordTime.toLocal();
      buf.writeln('${date.year}-${_pad(date.month)}-${_pad(date.day)},'
          '${_pad(date.hour)}:${_pad(date.minute)},'
          '$typeName,'
          '${r.value1},'
          '${r.value2 ?? ""},'
          '${r.unit},'
          '${r.note ?? ""}');
    }

    try {
      final dir = await getTemporaryDirectory();
      final fileName = '健康数据_${_formatDt(DateTime.now()).replaceAll(' ', '_')}.csv';
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(buf.toString());
      await Share.shareXFiles([XFile(file.path)], subject: '健康数据导出');
    } catch (e) {
      debugPrint('❌ 导出CSV失败: $e');
      await Share.share(buf.toString(), subject: '健康数据导出');
    }
  }

  double _avg(List<double> vals) =>
      vals.isEmpty ? 0 : vals.reduce((a, b) => a + b) / vals.length;

  String _pad(int n) => n.toString().padLeft(2, '0');

  String _formatDt(DateTime dt) {
    final d = dt.toLocal();
    return '${d.year}-${_pad(d.month)}-${_pad(d.day)} ${_pad(d.hour)}:${_pad(d.minute)}';
  }
}