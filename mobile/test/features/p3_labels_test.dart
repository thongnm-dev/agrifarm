import 'package:agrifarm/features/catalog/domain/catalog.dart';
import 'package:agrifarm/features/iot/domain/iot.dart';
import 'package:agrifarm/features/iot/presentation/iot_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('tồn kho theo đơn vị mua', () {
    const packs = [
      UnitConversion(unitId: 'u1', unitCode: 'goi', factorToBase: 100),
      UnitConversion(unitId: 'u2', unitCode: 'bao', factorToBase: 2000),
    ];

    test('số lớn đổi sang kg, lít và kèm số gói', () {
      expect(formatStock(5000, 'g', packs.sublist(0, 1)), '5 kg (50 gói)');
      expect(formatStock(-8500, 'g'), '-8,5 kg');
      expect(formatStock(1500, 'ml'), '1,5 lít');
      expect(formatStock(900, 'g'), '900 g');
    });

    test('đủ bao thì đếm bao, chưa đủ một gói thì không ghi', () {
      expect(formatStock(5000, 'g', packs), '5 kg (2,5 bao)');
      expect(formatStock(300, 'g', packs), '300 g (3 gói)');
      expect(formatStock(40, 'g', packs), '40 g');
    });

    test('số gói bị làm tròn thì ghi khoảng', () {
      expect(formatStock(333, 'g', packs), '333 g (khoảng 3,3 gói)');
    });
  });

  test('tên đầu nối dễ hiểu, mã lạ giữ nguyên', () {
    expect(channelLabel('pump1'), 'Bơm 1');
    expect(channelLabel('valve12'), 'Van 12');
    expect(channelLabel('soil2'), 'Cảm biến đất 2');
    expect(channelLabel('air_t'), 'Nhiệt độ không khí');
    expect(channelLabel('relay_x'), 'relay_x');
  });

  group('trục biểu đồ cảm biến', () {
    test('mốc tròn, bao hết số đo, tối đa năm khoảng', () {
      expect(sensorAxis(46.8, 83), (min: 40.0, max: 90.0, step: 10.0));
      expect(sensorAxis(24.2, 31.6), (min: 24.0, max: 32.0, step: 2.0));
      expect(sensorAxis(2310, 2980), (min: 2200.0, max: 3000.0, step: 200.0));
      for (final (lo, hi) in [(0.0, 0.0), (5.0, 5.0), (-3.0, 4.0), (0.0, 1e5), (99.7, 100.0)]) {
        final a = sensorAxis(lo, hi);
        expect(a.min <= lo && a.max >= hi && a.max > a.min, isTrue, reason: '$lo–$hi: $a');
        expect((a.max - a.min) / a.step, lessThanOrEqualTo(5));
      }
    });
  });
}
