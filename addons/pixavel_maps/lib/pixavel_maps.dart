/// `Ui::map()` and `Ui::place()` for Pixavel, drawn with flutter_map.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:pixavel/pixavel.dart';

class PixavelMaps extends PixavelPlugin {
  /// The pictures of the map come from [tiles]. Those of OpenStreetMap are free for a small
  /// app that says who it is with [appId], such as `com.example.shop`; for more than that,
  /// take a provider of your own and name it in [credit].
  const PixavelMaps({
    required this.appId,
    this.tiles = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    this.credit = '© OpenStreetMap contributors',
    this.tileProvider,
  });

  final String appId, tiles, credit;

  /// For a cache of your own, or tests.
  final TileProvider Function()? tileProvider;

  @override
  Map<String, UiBuilder> get components => {'map': (b) => _Places(b, this), 'place': (b) => _OnePlace(b, this)};

  List<Widget> _layers(BuildContext context) => [
    TileLayer(urlTemplate: tiles, userAgentPackageName: appId, maxNativeZoom: 19, tileProvider: tileProvider?.call()),
    Align(
      alignment: AlignmentDirectional.bottomEnd,
      child: ColoredBox(
        color: Colors.white70,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(credit, style: const TextStyle(fontSize: 10, color: Colors.black87)),
        ),
      ),
    ),
  ];
}

/// `{lat, lng}` or `[lat, lng]`; null for anything that is not on this planet.
LatLng? readPlace(Object? value) {
  final (lat, lng) = switch (value) {
    {'lat': final lat, 'lng': final lng} => (asNumber(lat), asNumber(lng)),
    [final lat, final lng] => (asNumber(lat), asNumber(lng)),
    _ => (null, null),
  };
  if (lat == null || lng == null || !(lat.abs() <= 90) || !(lng.abs() <= 180)) return null;
  return LatLng(lat.toDouble(), lng.toDouble());
}

Widget _frame(UiBuild b, Widget map) => SizedBox(
  height: b.size('height') ?? 300,
  child: ClipRRect(borderRadius: BorderRadius.circular(12), child: map),
);

class _Places extends StatefulWidget {
  const _Places(this.b, this.plugin);
  final UiBuild b;
  final PixavelMaps plugin;

  @override
  State<_Places> createState() => _PlacesState();
}

class _PlacesState extends State<_Places> {
  final _map = MapController();
  List<LatLng> _shown = const [];
  bool _isReady = false;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  CameraFit get _all => CameraFit.coordinates(
    coordinates: _shown,
    padding: const EdgeInsets.all(48),
    // One place alone would otherwise be shown from the doorstep.
    maxZoom: widget.b.number('zoom')?.clamp(1, 19).toDouble() ?? 15,
  );

  @override
  Widget build(BuildContext context) {
    final b = widget.b, places = <(LatLng, Object?)>[];
    if (b.value('items') case final List items) {
      for (final item in items) {
        if (readPlace(item) case final at?) places.add((at, item));
      }
    }
    final now = [for (final (at, _) in places) at];
    if (!listEquals(now, _shown)) {
      _shown = now;
      // It was loaded meanwhile, or searched: go where the places are.
      if (_isReady && now.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _shown.isNotEmpty) _map.fitCamera(_all);
        });
      }
    }
    final name = b.text('name'), color = Theme.of(context).colorScheme.primary;
    return _frame(
      b,
      FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: const LatLng(20, 0),
          initialZoom: 1,
          initialCameraFit: now.isEmpty ? null : _all,
          onMapReady: () => _isReady = true,
        ),
        children: [
          ...widget.plugin._layers(context).take(1),
          MarkerLayer(
            markers: [
              for (final (at, item) in places)
                Marker(
                  point: at,
                  width: 48,
                  height: 48,
                  alignment: Alignment.topCenter,
                  child: Semantics(
                    label: item is Map ? asText(item[name]) : null,
                    button: b.has('tap'),
                    child: Tooltip(
                      message: item is Map ? asText(item[name]) : '',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: b.has('tap') ? () => b.runFor('tap', {'event': item, 'item': item}) : null,
                        child: Icon(Icons.location_on, size: 48, color: color),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          ...widget.plugin._layers(context).skip(1),
        ],
      ),
    );
  }
}

class _OnePlace extends StatelessWidget {
  const _OnePlace(this.b, this.plugin);
  final UiBuild b;
  final PixavelMaps plugin;

  @override
  Widget build(BuildContext context) {
    final chosen = readPlace(b.model), near = chosen ?? readPlace(b.value('near'));
    return UiControl(
      b,
      isBox: false,
      builder: (decoration, changed) => InputDecorator(
        decoration: decoration,
        child: _frame(
          b,
          FlutterMap(
            options: MapOptions(
              initialCenter: near ?? const LatLng(20, 0),
              initialZoom: near == null ? 1 : 14,
              onTap: decoration.enabled
                  // Five digits are a metre.
                  ? (_, at) => changed({
                      'lat': double.parse(at.latitude.toStringAsFixed(5)),
                      'lng': double.parse(at.longitude.toStringAsFixed(5)),
                    })
                  : null,
            ),
            children: [
              ...plugin._layers(context).take(1),
              if (chosen != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: chosen,
                      width: 48,
                      height: 48,
                      alignment: Alignment.topCenter,
                      child: IgnorePointer(
                        child: Icon(Icons.location_on, size: 48, color: Theme.of(context).colorScheme.primary),
                      ),
                    ),
                  ],
                ),
              ...plugin._layers(context).skip(1),
            ],
          ),
        ),
      ),
    );
  }
}
