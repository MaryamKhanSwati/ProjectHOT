import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:latlong2/latlong.dart';

// A saved location shown on a map with a red pin, and the same map to move it.
// The numbers are never written on the screen.

const LatLng _start = LatLng(33.6844, 73.0479); // Islamabad

bool isInPakistan(double lat, double lng) =>
    lat >= 23.6 && lat <= 37.1 && lng >= 60.8 && lng <= 77.9;

/// A saved location as a point, or null when there is none.
LatLng? toPoint(dynamic latitude, dynamic longitude) {
  final lat = double.tryParse('${latitude ?? ''}');
  final lng = double.tryParse('${longitude ?? ''}');
  if (lat == null || lng == null || (lat == 0 && lng == 0)) return null;
  if (lat.abs() > 90 || lng.abs() > 180) return null;
  return LatLng(lat, lng);
}

/// The tip of the pin is on the point.
Marker redPin(LatLng point) => Marker(
      point: point,
      width: 40,
      height: 40,
      alignment: Alignment.topCenter,
      child: const Icon(Icons.location_on,
          key: ValueKey('red-pin'), size: 40, color: Colors.red),
    );

/// The credit the OpenStreetMap tile rules ask for.
class MapCredit extends StatelessWidget {
  const MapCredit({super.key, this.alignment = Alignment.bottomRight});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Align(
        alignment: alignment,
        child: const ColoredBox(
          color: Color(0xCCFFFFFF),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            child: Text('© OpenStreetMap contributors',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 9, color: Colors.black87)),
          ),
        ),
      );
}

class _PinMap extends StatefulWidget {
  const _PinMap({required this.point, required this.height, this.onTap});

  final LatLng? point;
  final double height;
  final ValueChanged<LatLng>? onTap;

  @override
  State<_PinMap> createState() => _PinMapState();
}

class _PinMapState extends State<_PinMap> {
  final MapController _controller = MapController();

  @override
  void didUpdateWidget(_PinMap old) {
    super.didUpdateWidget(old);
    final point = widget.point;
    // A location picked elsewhere, or loaded after the map was drawn.
    if (point != null && point != old.point) {
      _controller.move(point, _controller.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: widget.height,
          child: FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: widget.point ?? _start,
              initialZoom: 14,
              interactionOptions: InteractionOptions(
                flags: widget.onTap == null
                    ? InteractiveFlag.none
                    : InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onTap: widget.onTap == null
                  ? null
                  : (_, point) => widget.onTap!(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.house_of_tutor',
              ),
              if (widget.point != null)
                MarkerLayer(markers: [redPin(widget.point!)]),
              const MapCredit(),
            ],
          ),
        ),
      );
}

/// Shows a saved location.
class LocationView extends StatelessWidget {
  const LocationView(
      {super.key,
      required this.latitude,
      required this.longitude,
      this.height = 170});

  final dynamic latitude;
  final dynamic longitude;
  final double height;

  @override
  Widget build(BuildContext context) {
    final point = toPoint(latitude, longitude);
    return point == null
        ? const Text('Location not set.', style: TextStyle(color: Colors.grey))
        : _PinMap(point: point, height: height);
  }
}

/// Tap anywhere to move the red pin.
class LocationPicker extends StatelessWidget {
  const LocationPicker(
      {super.key,
      required this.latitude,
      required this.longitude,
      required this.onChanged,
      this.height = 240});

  final dynamic latitude;
  final dynamic longitude;
  final ValueChanged<LatLng> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Tap the map to place your location pin.',
              style: TextStyle(color: Colors.grey, fontSize: 13)),
          const SizedBox(height: 6),
          _PinMap(
            point: toPoint(latitude, longitude),
            height: height,
            onTap: (point) {
              if (!isInPakistan(point.latitude, point.longitude)) {
                showNotice(context, 'Outside Pakistan',
                    'Please select a location within Pakistan.');
                return;
              }
              onChanged(point);
            },
          ),
        ],
      );
}
