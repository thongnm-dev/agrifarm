import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../network/api_exception.dart';
import '../providers.dart';
import '../widgets/app_tile.dart';

/// Định dạng xuất file (Phase 1b).
enum ExportFormat {
  pdf('pdf', 'PDF', Icons.picture_as_pdf_outlined),
  xlsx('xlsx', 'Excel', Icons.table_view_outlined);

  const ExportFormat(this.code, this.label, this.icon);
  final String code;
  final String label;
  final IconData icon;
}

/// Tên file an toàn: chỉ giữ chữ, số, gạch; luôn có đúng đuôi định dạng.
String exportFileName(String? suggested, String fallback, ExportFormat f) {
  var name = (suggested == null || suggested.isEmpty) ? fallback : suggested;
  name = p.basename(name).replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
  final ext = '.${f.code}';
  return name.toLowerCase().endsWith(ext) ? name : '$name$ext';
}

/// Tải file từ server (cần mạng) rồi mở bảng chia sẻ để lưu, gửi Zalo, email...
Future<void> downloadAndShare(
  BuildContext context,
  WidgetRef ref, {
  required String path,
  required Map<String, dynamic> query,
  required ExportFormat format,
  required String fallbackName,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(SnackBar(content: Text('Đang tạo file ${format.label}...')));
  try {
    final res = await ref.read(apiClientProvider).getBytes(path, query: {...query, 'format': format.code});
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, exportFileName(res.filename, fallbackName, format)));
    await file.writeAsBytes(res.bytes, flush: true);
    messenger.hideCurrentSnackBar();
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: p.basename(file.path)));
  } on ApiException catch (e) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(e.isNetwork ? 'Cần kết nối mạng để xuất file.' : e.message)));
  }
}

/// Bảng chọn PDF hoặc Excel.
Future<ExportFormat?> pickExportFormat(BuildContext context) => showModalBottomSheet<ExportFormat>(
  context: context,
  useSafeArea: true,
  builder: (ctx) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const ListTile(title: Text('Xuất file', style: TextStyle(fontWeight: FontWeight.w700))),
      for (final f in ExportFormat.values)
        AppTile(
          margin: AppTile.inset,
          leading: Icon(f.icon),
          title: Text(f.label),
          subtitle: Text(f == ExportFormat.pdf ? 'Để in hoặc gửi' : 'Để xem, lọc và tính tiếp'),
          onTap: () => Navigator.pop(ctx, f),
        ),
      const SizedBox(height: 8),
    ],
  ),
);
