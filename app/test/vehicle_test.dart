import 'package:flutter_test/flutter_test.dart';
import 'package:wrotransit_app/features/vehicles/data/models/vehicle.dart';

void main() {
  final now = DateTime.utc(2026, 11, 14, 8, 30, 20);

  Vehicle vehicle({String? type = 'tram', num? lat = 51, String? time = '2026-11-14T08:30:00Z'}) =>
      Vehicle.fromJson({
        'vehicle_id': 'test-1',
        'line': '4',
        'vehicle_type': type,
        'lat': lat,
        'lon': 17,
        'recorded_at': time,
        'delay_s': null,
      });

  test('parses position and vehicle type from API', () {
    final tram = vehicle();
    expect(tram.vehicleType, 'tram');
    expect(tram.lat, 51.0);
    expect(tram.hasPosition, isTrue);
    expect(tram.isStaleAt(now), isFalse);
  });

  test('filters vehicles by type without guessing missing types', () {
    expect(vehicle().matchesFilter(trams: true, buses: false), isTrue);
    expect(vehicle(type: 'bus').matchesFilter(trams: true, buses: false), isFalse);
    expect(vehicle(type: null).matchesFilter(trams: true, buses: true), isTrue);
    expect(vehicle(type: null).matchesFilter(trams: false, buses: true), isFalse);
  });

  test('marks old or unknown timestamps stale and rejects invalid positions', () {
    expect(vehicle().isStaleAt(now.add(const Duration(seconds: 11))), isTrue);
    expect(vehicle(time: null).isStaleAt(now), isTrue);
    expect(vehicle(lat: null).hasPosition, isFalse);
    expect(vehicle(lat: 100).hasPosition, isFalse);
  });
}
