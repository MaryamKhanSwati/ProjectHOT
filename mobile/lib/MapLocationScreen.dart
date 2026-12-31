import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/LocationMap.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Address name of a map point (OpenStreetMap, the same service the API uses).
/// Returns null when the lookup fails.
Future<String?> addressFor(LatLng point) async {
  try {
    final response = await http.get(
      Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': '${point.latitude}',
        'lon': '${point.longitude}',
        'format': 'json',
        // English names: the database column cannot store Urdu script.
        'accept-language': 'en',
      }),
      headers: {'User-Agent': 'HouseOfTutorApp/1.0'},
    ).timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return null;

    final data = jsonDecode(utf8.decode(response.bodyBytes));
    final name = data is Map ? data['display_name']?.toString().trim() : null;
    return name == null || name.isEmpty ? null : name;
  } catch (_) {
    return null;
  }
}

/// Places in Pakistan with this name. Throws when the search is not possible.
Future<List<({String name, LatLng point})>> searchPlaces(String text) async {
  final response = await http.get(
    Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': text,
      'format': 'json',
      'countrycodes': 'pk',
      'addressdetails': '1',
      'accept-language': 'en',
      'limit': '6',
    }),
    headers: {'User-Agent': 'HouseOfTutorApp/1.0'},
  ).timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) throw Exception('Search failed');
  final data = jsonDecode(utf8.decode(response.bodyBytes));
  final places = <({String name, LatLng point})>[];
  for (final item in data is List ? data : const []) {
    if (item is! Map) continue;
    final point = toPoint(item['lat'], item['lon']);
    final name = '${item['display_name'] ?? ''}'.trim();
    final address = item['address'];
    final country = address is Map ? address['country_code'] : null;
    if (point == null || name.isEmpty) continue;
    if (country != null && '$country'.toLowerCase() != 'pk') continue;
    if (!isInPakistan(point.latitude, point.longitude)) continue;
    places.add((name: name, point: point));
  }
  return places;
}

/// Pops with the chosen point, or null when the user goes back.
class MapLocationScreen extends StatefulWidget {
  final LatLng? initialLocation;

  const MapLocationScreen({super.key, this.initialLocation});

  @override
  State<MapLocationScreen> createState() => _MapLocationScreenState();
}

class _MapLocationScreenState extends State<MapLocationScreen> {
  static const Color _primary = Color(0xFF139675);
  static const LatLng _defaultLocation = LatLng(33.6844, 73.0479); // Islamabad

  final MapController _mapController = MapController();
  final TextEditingController _query = TextEditingController();
  late LatLng _pin = widget.initialLocation ?? _defaultLocation;

  Timer? _delay;
  int _latestSearch = 0; // answers to older searches are ignored
  bool _searching = false;
  String? _searchMessage;
  List<({String name, LatLng point})> _results = [];

  @override
  void dispose() {
    _delay?.cancel();
    _query.dispose();
    _mapController.dispose();
    super.dispose();
  }

  // -------------------------------------------------------- search

  void _resetSearch() {
    _delay?.cancel();
    _latestSearch++;
    _searching = false;
    _searchMessage = null;
    _results = [];
  }

  void _onQueryChanged(String text) {
    setState(_resetSearch);
    if (text.trim().length < 3) return;
    _delay = Timer(const Duration(milliseconds: 700), _search);
  }

  Future<void> _search() async {
    final text = _query.text.trim();
    if (text.length < 2) return;
    setState(() {
      _resetSearch();
      _searching = true;
    });
    final search = _latestSearch;
    var results = <({String name, LatLng point})>[];
    String? message;
    try {
      results = await searchPlaces(text);
      if (results.isEmpty) {
        message = 'No places found in Pakistan. Try a different name.';
      }
    } catch (_) {
      message = 'Could not search right now. Check your internet connection.';
    }
    if (!mounted || search != _latestSearch) return;
    setState(() {
      _searching = false;
      _results = results;
      _searchMessage = message;
    });
  }

  void _choose(({String name, LatLng point}) place) {
    FocusScope.of(context).unfocus();
    setState(() {
      _resetSearch();
      _pin = place.point;
      _query.text = place.name.split(',').take(2).join(',').trim();
    });
    _mapController.move(place.point, 15);
  }

  // ----------------------------------------------------------- pin

  bool _allowed(LatLng point) {
    if (isInPakistan(point.latitude, point.longitude)) return true;
    showNotice(context, 'Outside Pakistan',
        'Please select a location within Pakistan.');
    return false;
  }

  void _placePin(LatLng point) {
    FocusScope.of(context).unfocus();
    if (!_allowed(point)) return;
    setState(() {
      _resetSearch();
      _pin = point;
    });
  }

  void _submitLocation() {
    if (_allowed(_pin)) Navigator.pop(context, _pin);
  }

  // ------------------------------------------------------------ UI

  BoxDecoration _box(double radius) => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      );

  Widget _header() => Container(
        padding: const EdgeInsets.all(12),
        decoration: _box(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child:
                      const Icon(Icons.my_location, color: _primary, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select Your Location',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Search or tap on the map to drop a pin (Pakistan only)',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _query,
              onChanged: _onQueryChanged,
              onSubmitted: (_) => _search(),
              textInputAction: TextInputAction.search,
              autocorrect: false,
              decoration: InputDecoration(
                hintText: 'Search city, area or address in Pakistan',
                hintStyle: const TextStyle(fontSize: 13, color: Colors.grey),
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searching
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : _query.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: () => setState(() {
                              _resetSearch();
                              _query.clear();
                            }),
                          ),
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFF1F5F9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _resultList() => Container(
        constraints: const BoxConstraints(maxHeight: 260),
        decoration: _box(12),
        child: Material(
          color: Colors.transparent,
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              if (_searchMessage != null)
                ListTile(
                  leading: const Icon(Icons.search_off, color: Colors.grey),
                  title: Text(_searchMessage!,
                      style: const TextStyle(fontSize: 13)),
                ),
              for (final place in _results)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.place, color: _primary),
                  title: Text(
                    place.name.split(',').first.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: place.name.contains(',')
                      ? Text(
                          place.name.split(',').skip(1).join(',').trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        )
                      : null,
                  onTap: () => _choose(place),
                ),
            ],
          ),
        ),
      );

  Widget _hint() => IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: _box(20),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.touch_app, size: 16, color: Colors.black54),
              SizedBox(width: 6),
              Text(
                'Tap anywhere to update marker location',
                style: TextStyle(fontSize: 12, color: Colors.black87),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        // The keyboard covers the button instead of pushing it over the results.
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _pin,
                initialZoom: 13,
                onTap: (_, point) => _placePin(point),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.house_of_tutor',
                ),
                MarkerLayer(markers: [redPin(_pin)]),
                const MapCredit(alignment: Alignment.centerRight),
              ],
            ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 10,
              left: 16,
              right: 16,
              child: Column(
                children: [
                  _header(),
                  const SizedBox(height: 10),
                  if (_results.isNotEmpty || _searchMessage != null)
                    _resultList()
                  else
                    _hint(),
                ],
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 15,
                      offset: Offset(0, -4),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _submitLocation,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.check_circle_outline, size: 20),
                      label: const Text(
                        'Confirm Location',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
