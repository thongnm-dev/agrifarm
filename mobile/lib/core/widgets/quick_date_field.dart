import 'package:material_ui/material_ui.dart';

import '../util/formatters.dart';
import 'chip_scroll_row.dart';

/// Chọn ngày bằng một chạm: "Hôm nay", "Hôm qua", hoặc chip lịch "Khác" mở lịch.
/// Hầu hết lần ghi ngoài vườn là việc vừa làm hôm nay hoặc hôm qua, nên không bắt người dùng mở lịch.
/// Khi đã chọn một ngày khác, chip thứ ba hiện chính ngày đó.
class QuickDateField extends StatelessWidget {
  const QuickDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.future = false,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;

  /// Mặc định là hôm nay: việc đã làm không ghi cho ngày mai.
  final DateTime? lastDate;

  /// Ngày cho việc sắp làm (nhắc việc): chip thứ hai là "Ngày mai" thay vì "Hôm qua", lịch mở tới 2 năm sau.
  final bool future;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final today = _day(DateTime.now());
    final other = future ? today.add(const Duration(days: 1)) : today.subtract(const Duration(days: 1));
    final v = _day(value);
    final isToday = v == today;
    final isYesterday = v == other;
    final last = lastDate ?? (future ? DateTime(today.year + 2, 12, 31) : today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        ChipScrollRow(
          children: [
            // Không hiện dấu tích: màu nền đã cho biết chip nào đang chọn, và cả 3 chip vừa một dòng trên máy 360dp.
            ChoiceChip(
              showCheckmark: false,
              label: const Text('Hôm nay'),
              selected: isToday,
              onSelected: (_) => onChanged(today),
            ),
            ChoiceChip(
              showCheckmark: false,
              label: Text(future ? 'Ngày mai' : 'Hôm qua'),
              selected: isYesterday,
              onSelected: (_) => onChanged(other),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.calendar_today, size: 18),
              showCheckmark: false,
              label: Text(isToday || isYesterday ? 'Khác' : formatDate(isoDate(v))),
              selected: !isToday && !isYesterday,
              onSelected: (_) async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: v.isAfter(last) ? last : v,
                  firstDate: firstDate ?? DateTime(2015),
                  lastDate: last,
                  locale: const Locale('vi'),
                  helpText: label.toUpperCase(),
                );
                if (d != null) onChanged(d);
              },
            ),
          ],
        ),
      ],
    );
  }
}
