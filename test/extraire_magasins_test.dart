import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../tools/extraire_magasins.dart';

const _attendu = {
  'Lidl\t45.19\t5.72\t',
  'Delhaize é\t50.85\t4.35\t',
  'Carrefour City\t45.18\t5.7\t', // surface (centre du rectangle), proximité à enseigne connue
}; // « Tabac du coin » (proximité sans enseigne) est écarté

void main() {
  for (final f in ['mini_pois.shp.zip', 'mini_pois64.shp.zip']) {
    test('extraction des supermarchés depuis un shapefile Geofabrik ($f)', () async {
      final lignes = <String>{};
      await extraire('test/fixtures/$f', lignes);
      final loc = <String>{};
      await extraire('test/fixtures/$f', lignes, loc);
      expect(lignes, _attendu);
      expect(loc, {"Saint-Martin-d'Hères\t45.185\t5.765", 'Grenoble\t45.0\t5.0'}); // le hameau est écarté
      expect(contenuFichier(lignes).split('\n').where((l) => l.isNotEmpty && !l.startsWith('#')).length, 3);
    });
  }

  test('extraction par requêtes HTTP à plages (serveur local) : seules les parties utiles sont lues', () async {
    final octets = File('test/fixtures/mini_pois.shp.zip').readAsBytesSync();
    final serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var plages = 0;
    serveur.listen((req) async {
      final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(req.headers.value('range') ?? '');
      if (m == null) {
        req.response.statusCode = 200;
        req.response.add(octets);
      } else {
        plages++;
        final a = int.parse(m.group(1)!), b = int.parse(m.group(2)!).clamp(0, octets.length - 1);
        req.response.statusCode = 206;
        req.response.headers.set('content-range', 'bytes $a-$b/${octets.length}');
        req.response.add(octets.sublist(a, b + 1));
      }
      await req.response.close();
    });
    final lignes = <String>{};
    await extraire('http://127.0.0.1:${serveur.port}/mini.shp.zip', lignes);
    await serveur.close(force: true);
    expect(lignes, _attendu);
    expect(plages, greaterThan(3));
  });

  test('adresses Geofabrik : 22 régions françaises + la Belgique', () {
    expect(urls.length, 23);
    expect(urls.first, 'https://download.geofabrik.de/europe/france/alsace/alsace-latest-free.shp.zip');
    expect(urls.last, 'https://download.geofabrik.de/europe/belgium/belgium-latest-free.shp.zip');
  });
}
