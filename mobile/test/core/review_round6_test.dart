import 'package:agrifarm/core/util/formatters.dart';
import 'package:agrifarm/features/iot/domain/iot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chữ trên ảnh đại diện lấy chữ đầu của tên (từ cuối họ tên)', () {
    expect(nameInitial('Nguyễn Văn Thông'), 'T');
    expect(nameInitial('  lan  '), 'L');
    expect(nameInitial(''), '?');
    expect(nameInitial(null), '?');
  });

  test('mức độ ẩm của vườn ghi rõ khi chỉ một phần đầu dò lệch ngưỡng', () {
    OrchardIot o(String level, int probes, int atLevel) => OrchardIot.fromJson({
          'orchard_id': 'o1',
          'level': level,
          'soil_moisture': '34.8',
          'probe_count': probes,
          'level_count': atLevel,
        });
    expect(o('LOW', 2, 1).levelLabel, '1/2 điểm thấp');
    expect(o('LOW', 2, 2).levelLabel, SensorLevel.low.label);
    expect(o('LOW', 1, 1).levelLabel, SensorLevel.low.label);
    expect(o('NORMAL', 2, 2).levelLabel, SensorLevel.normal.label);
    // Server cũ chưa gửi số đầu dò: giữ nhãn cũ.
    expect(o('LOW', 0, 0).levelLabel, SensorLevel.low.label);
  });
}
