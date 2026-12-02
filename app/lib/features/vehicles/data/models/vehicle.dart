class Vehicle {
  const Vehicle({
    required this.vehicleId,
    required this.line,
    required this.lat,
    required this.lon,
    required this.recordedAt,
    required this.delayS,
    this.vehicleType,
  });

  final String vehicleId;
  final String? line;
  final double? lat;
  final double? lon;
  final DateTime? recordedAt;
  final int? delayS;
  final String? vehicleType;

  bool get hasPosition =>
      lat != null && lon != null &&
      lat!.isFinite && lon!.isFinite &&
      lat!.abs() <= 90 && lon!.abs() <= 180;

  bool isStaleAt(DateTime now) => recordedAt == null ||
      now.difference(recordedAt!) > const Duration(seconds: 30);

  bool matchesFilter({required bool trams, required bool buses}) {
    if (vehicleType == 'tram') return trams;
    if (vehicleType == 'bus') return buses;
    return trams && buses;
  }

  factory Vehicle.fromJson(Map<String, dynamic> json) => Vehicle(
        vehicleId: json['vehicle_id'] as String,
        line: json['line'] as String?,
        vehicleType: json['vehicle_type'] as String?,
        lat: (json['lat'] as num?)?.toDouble(),
        lon: (json['lon'] as num?)?.toDouble(),
        recordedAt: json['recorded_at'] == null
            ? null
            : DateTime.parse(json['recorded_at'] as String),
        delayS: json['delay_s'] as int?,
      );
}
