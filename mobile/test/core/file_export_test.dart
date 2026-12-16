import 'package:agrifarm/core/export/file_export.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tên file xuất an toàn và đúng đuôi', () {
    expect(exportFileName('nhat-ky-vuon-a-20260601-20261216.pdf', 'x', ExportFormat.pdf),
        'nhat-ky-vuon-a-20260601-20261216.pdf');
    expect(exportFileName(null, 'bao-cao', ExportFormat.xlsx), 'bao-cao.xlsx');
    expect(exportFileName('../../etc/passwd', 'x', ExportFormat.pdf), 'passwd.pdf');
    expect(exportFileName('Vườn A.xlsx', 'x', ExportFormat.xlsx), 'V--n-A.xlsx');
  });
}
