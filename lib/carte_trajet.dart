import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'geo.dart';
import 'theme.dart';

/// Carte du trajet : domicile → magasins → retour, en plan ou en vue satellite.
class CarteTrajet extends StatefulWidget {
  final Point depart;
  final List<(String, Point)> magasins; // dans l'ordre du trajet
  final List<Point> trace; // route réelle si connue, sinon vide (ligne droite)
  const CarteTrajet({super.key, required this.depart, required this.magasins, this.trace = const []});
  @override
  State<CarteTrajet> createState() => _CarteTrajetState();
}

class _CarteTrajetState extends State<CarteTrajet> {
  bool _satellite = false;
  final _ctrl = MapController();

  /// Cadre centré sur le domicile qui contient aussi tous les magasins (symétrique autour de la maison).
  CameraFit _cadreMaison() {
    final d = widget.depart;
    var dLat = 0.002, dLon = 0.002;
    for (final m in widget.magasins) {
      dLat = dLat < (m.$2.lat - d.lat).abs() ? (m.$2.lat - d.lat).abs() : dLat;
      dLon = dLon < (m.$2.lon - d.lon).abs() ? (m.$2.lon - d.lon).abs() : dLon;
    }
    return CameraFit.bounds(bounds: LatLngBounds(LatLng(d.lat - dLat, d.lon - dLon), LatLng(d.lat + dLat, d.lon + dLon)), padding: const EdgeInsets.all(44), maxZoom: 16);
  }

  LatLng _l(Point p) => LatLng(p.lat, p.lon);

  @override
  Widget build(BuildContext context) {
    final pts = [widget.depart, ...widget.magasins.map((m) => m.$2)];
    final ligne = widget.trace.length >= 2 ? widget.trace : [...pts, widget.depart];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Carte du trajet', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700))),
        BoutonPuce('Plan', actif: !_satellite, onTap: () => setState(() => _satellite = false)),
        BoutonPuce('Satellite', actif: _satellite, onTap: () => setState(() => _satellite = true)),
      ]),
      SizedBox(
        height: 300,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: kIsWeb
              ? Center(child: Text('Carte disponible sur téléphone et PC.', style: TextStyle(color: C.muted)))
              : Stack(children: [
                  FlutterMap(
                  mapController: _ctrl,
                  key: ValueKey('${widget.magasins.length}|${widget.trace.length}'),
                  options: MapOptions(
                    initialCameraFit: pts.length > 1 ? _cadreMaison() : null,
                    initialCenter: _l(widget.depart),
                    initialZoom: 14,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: _satellite ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}' : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'fr.panieco.panieco',
                    ),
                    PolylineLayer(polylines: [Polyline(points: [for (final p in ligne) _l(p)], strokeWidth: 5, color: C.orange, borderStrokeWidth: 2, borderColor: Colors.black54)]),
                    MarkerLayer(markers: [
                      Marker(point: _l(widget.depart), width: 36, height: 36, child: const Icon(Icons.home_rounded, color: Colors.white, size: 30, shadows: [Shadow(blurRadius: 4)])),
                      for (var i = 0; i < widget.magasins.length; i++)
                        Marker(
                          point: _l(widget.magasins[i].$2),
                          width: 28,
                          height: 28,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: C.orange, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                            child: Text('${i + 1}', style: const TextStyle(color: C.ink, fontWeight: FontWeight.w800, fontSize: T.texte)),
                          ),
                        ),
                    ]),
                  ],
                ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Tooltip(
                      message: 'Recentrer : maison au milieu, tous les magasins visibles',
                      child: Material(
                        color: C.card,
                        shape: const CircleBorder(),
                        elevation: 3,
                        child: IconButton(key: const Key('recentrer-carte'), onPressed: () => _ctrl.fitCamera(_cadreMaison()), icon: Icon(Icons.my_location_rounded, color: C.orange)),
                      ),
                    ),
                  ),
                ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Text('${[for (var i = 0; i < widget.magasins.length; i++) '${i + 1}. ${widget.magasins[i].$1}'].join('  ·  ')}\n${_satellite ? 'Imagerie © Esri' : 'Fond de carte © OpenStreetMap'}${widget.trace.length < 2 ? ' · tracé schématique (route non calculée)' : ''}', style: TextStyle(color: C.muted, fontSize: T.petit)),
      ),
    ]);
  }
}
