import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/http_client.dart';
import '../../lines/data/models/shape.dart';
import '../../lines/data/shapes_repository.dart';
import '../../stops/data/models/stop.dart';
import '../../stops/data/stops_repository.dart';
import '../../vehicles/data/models/vehicle.dart';
import '../../vehicles/data/vehicles_repository.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const _wroclawCenter = LatLng(51.107883, 17.038538);

  final _mapController = MapController();
  StreamSubscription<MapEvent>? _mapEventSub;
  Timer? _debounce;
  Timer? _vehicleTimer;
  bool _vehiclesLoading = false;
  bool _viewportLoading = false;
  int _viewportRequest = 0;
  String? _vehicleError;
  String? _viewportError;
  DateTime? _lastVehicleUpdate;
  List<Vehicle> _vehicles = [];

  bool _showTrams = true;
  bool _showBuses = true;
  String _lineFilter = '';
  LatLng? _userPosition;
  String? _locationError;

  List<Stop> _stops = [];
  List<Shape> _shapes = [];

  @override
  void initState() {
    super.initState();
    _mapEventSub = _mapController.mapEventStream.listen((event) {
      if (event is MapEventMoveEnd || event is MapEventFlingAnimationEnd) {
        _scheduleFetch();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fetchViewportData();
      _fetchVehicles();
      _vehicleTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        _fetchVehicles();
        if (_viewportError != null && !_viewportLoading) {
          _fetchViewportData();
        }
      });
    });
  }

  @override
  void dispose() {
    _mapEventSub?.cancel();
    _debounce?.cancel();
    _vehicleTimer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _scheduleFetch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _fetchViewportData);
  }

  Future<void> _fetchVehicles() async {
    if (!mounted || _vehiclesLoading) return;
    setState(() => _vehiclesLoading = true);
    try {
      final vehicles = await ref.read(vehiclesRepositoryProvider).getVehicles();
      if (!mounted) return;
      setState(() {
        _vehicles = vehicles.where((vehicle) => vehicle.hasPosition).toList();
        _lastVehicleUpdate = DateTime.now();
        _vehicleError = null;
        _vehiclesLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _vehicleError = apiErrorMessage(error);
        _vehiclesLoading = false;
      });
    }
  }

  Future<void> _fetchViewportData() async {
    if (!mounted) return;
    final request = ++_viewportRequest;
    final bounds = _mapController.camera.visibleBounds;
    final bbox =
        '${bounds.southWest.longitude},${bounds.southWest.latitude},'
        '${bounds.northEast.longitude},${bounds.northEast.latitude}';
    setState(() => _viewportLoading = true);
    try {
      final stops = await ref.read(stopsRepositoryProvider).getStopsInBbox(bbox);
      if (!mounted || request != _viewportRequest) return;
      final shapes = await ref.read(shapesRepositoryProvider).getShapesInBbox(bbox);
      if (!mounted || request != _viewportRequest) return;
      setState(() {
        _stops = stops;
        _shapes = shapes;
        _viewportError = null;
        _viewportLoading = false;
      });
    } catch (error) {
      if (!mounted || request != _viewportRequest) return;
      setState(() {
        _viewportError = apiErrorMessage(error);
        _viewportLoading = false;
      });
    }
  }

  String _vehicleStatus(DateTime now) {
    if (_vehicleError != null) {
      return '${_vehicleError!}${_lastVehicleUpdate != null ? ' Last known positions shown.' : ''}';
    }
    if (_lastVehicleUpdate == null) return 'Loading vehicles...';
    if (_vehicles.isEmpty) return 'No vehicle positions available.';
    final fresh = _vehicles.where((v) => !v.isStaleAt(now)).length;
    final stale = _vehicles.length - fresh;
    return 'All vehicles: $fresh live · $stale stale (>30 s or unknown time)';
  }

  Future<void> _locateUser() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!mounted) return;
        setState(() => _locationError = 'Location services are disabled.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() => _locationError = 'Location permission denied.');
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      final userLatLng = LatLng(position.latitude, position.longitude);
      setState(() {
        _userPosition = userLatLng;
        _locationError = null;
      });
      _mapController.move(userLatLng, 15);
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationError = 'Could not determine your location.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final lastUpdate = _lastVehicleUpdate;
    final updateTime = lastUpdate?.toIso8601String().substring(11, 19);
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: const MapOptions(
              initialCenter: _wroclawCenter,
              initialZoom: 14,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'pl.edu.pwr.wrotransit',
              ),
              PolylineLayer(
                polylines: [
                  for (final shape in _shapes)
                    if ((shape.isTram && _showTrams) ||
                        (shape.isBus && _showBuses) ||
                        (!shape.isTram && !shape.isBus))
                      Polyline(
                        points: shape.points,
                        strokeWidth: 3,
                        color: shape.isTram ? Colors.red : Colors.indigo,
                      ),
                ],
              ),
              MarkerLayer(
                markers: [
                  for (final stop in _stops)
                    Marker(
                      point: LatLng(stop.lat, stop.lon),
                      width: 14,
                      height: 14,
                      child: _StopMarker(stop: stop),
                    ),
                  for (final vehicle in _vehicles)
                    if (vehicle.matchesFilter(trams: _showTrams, buses: _showBuses) &&
                        (_lineFilter.isEmpty ||
                            (vehicle.line ?? '').toLowerCase() == _lineFilter))
                      Marker(
                        point: LatLng(vehicle.lat!, vehicle.lon!),
                        width: 52,
                        height: 28,
                        child: _VehicleMarker(
                          vehicle: vehicle,
                          stale: _vehicleError != null || vehicle.isStaleAt(now),
                        ),
                      ),
                  if (_userPosition != null)
                    Marker(
                      point: _userPosition!,
                      child: const Icon(Icons.my_location, color: Colors.blue),
                    ),
                ],
              ),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Column(
              children: [
                TextField(
                  onChanged: (value) => setState(() {
                    _lineFilter = value.trim().toLowerCase();
                  }),
                  decoration: const InputDecoration(
                    hintText: 'Filter vehicles by line',
                    prefixIcon: Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilterChip(
                      label: const Text('Trams'),
                      avatar: const Icon(Icons.tram, size: 18),
                      selected: _showTrams,
                      onSelected: (value) => setState(() => _showTrams = value),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Buses'),
                      avatar: const Icon(Icons.directions_bus, size: 18),
                      selected: _showBuses,
                      onSelected: (value) => setState(() => _showBuses = value),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_vehicleStatus(now)),
                              if (updateTime != null)
                                Text('Last API refresh: $updateTime',
                                    style: Theme.of(context).textTheme.bodySmall),
                              if (_viewportError != null)
                                Text('Map overlays: $_viewportError Keeping previous data.'),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh map data',
                          onPressed: _vehiclesLoading || _viewportLoading ? null : () {
                            _fetchVehicles();
                            _fetchViewportData();
                          },
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_locationError != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(_locationError!, style: const TextStyle(color: Colors.red)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _locateUser,
        child: const Icon(Icons.my_location),
      ),
    );
  }
}

/// A small white dot with a coloured ring: red for tram-only, indigo for bus-only, purple
/// when a stop serves both, grey when the mode isn't known yet.
class _StopMarker extends StatelessWidget {
  const _StopMarker({required this.stop});

  final Stop stop;

  @override
  Widget build(BuildContext context) {
    final Color ringColor;
    if (stop.servesTram && stop.servesBus) {
      ringColor = Colors.purple;
    } else if (stop.servesTram) {
      ringColor = Colors.red;
    } else if (stop.servesBus) {
      ringColor = Colors.indigo;
    } else {
      ringColor = Colors.grey;
    }

    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: ringColor, width: 2),
      ),
    );
  }
}

class _VehicleMarker extends StatelessWidget {
  const _VehicleMarker({required this.vehicle, required this.stale});

  final Vehicle vehicle;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (stale) {
      color = Colors.grey.shade700;
    } else if (vehicle.vehicleType == 'tram') {
      color = Colors.red.shade700;
    } else if (vehicle.vehicleType == 'bus') {
      color = Colors.indigo.shade700;
    } else {
      color = Colors.blueGrey.shade700;
    }
    final line = vehicle.line ?? '?';
    return Tooltip(
      message: '$line · ${vehicle.vehicleId}${stale ? ' · stale position' : ''}',
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              stale ? Icons.history : vehicle.vehicleType == 'tram'
                  ? Icons.tram : vehicle.vehicleType == 'bus'
                      ? Icons.directions_bus : Icons.location_on,
              color: Colors.white,
              size: 14,
            ),
            const SizedBox(width: 2),
            Flexible(child: Text(line, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
          ],
        ),
      ),
    );
  }
}
