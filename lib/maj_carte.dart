import 'package:flutter/material.dart';
import 'maj_service.dart';
import 'store.dart';
import 'theme.dart';

String heureCourte(DateTime? d) {
  if (d == null) return '';
  final h = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  return d.day == DateTime.now().day && DateTime.now().difference(d).inHours < 24 ? h : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} $h';
}

/// Carte « Mise à jour » de l'onglet Offres : un seul état, ligne par ligne, toujours exact.
class CarteMaj extends StatelessWidget {
  final Store store;
  final MajService service;
  final VoidCallback? surActualiser;
  const CarteMaj({super.key, required this.store, required this.service, this.surActualiser});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([service, store]),
        builder: (_, __) {
          final lignes = service.lignes;
          final fait = lignes.where((l) => l.etat == EtatSource.ok || l.etat == EtatSource.echec).length;
          final echec = lignes.any((l) => l.etat == EtatSource.echec);
          final titre = service.enCours
              ? 'Mise à jour en cours · $fait sur ${lignes.length}'
              : service.horsLigne
                  ? 'Hors ligne'
                  : lignes.isEmpty
                      ? 'Mise à jour des offres'
                      : echec
                          ? 'Mise à jour incomplète'
                          : 'Tout est à jour';
          final derniere = service.derniereComplete ?? store.derniereMaj;
          final sousTitre = service.enCours
              ? '${store.pays} · rayon ${store.rayonKm.toStringAsFixed(0)} km · ${service.raison.toLowerCase()}'
              : derniere == null
                  ? 'Pas encore de mise à jour.'
                  : 'Dernière mise à jour : ${heureCourte(derniere)}';
          return Carte(
            key: const Key('carte-maj'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(titre, key: const Key('maj-titre'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: T.texte))),
                if (service.enCours) SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: C.orange))
                else if (!service.horsLigne && lignes.isNotEmpty) Icon(echec ? Icons.error_outline_rounded : Icons.check_circle_rounded, color: echec ? Colors.redAccent : Colors.green, size: 20),
              ]),
              Text(sousTitre, style: TextStyle(color: C.muted, fontSize: T.petit)),
              if (service.enCours && lignes.isNotEmpty)
                Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: fait / lignes.length, minHeight: 7, color: C.orange, backgroundColor: C.bg))),
              for (final l in lignes)
                Padding(
                  key: Key('maj-${l.nom}'),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    SizedBox(width: 24, child: switch (l.etat) {
                      EtatSource.enCours => SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: C.orange)),
                      EtatSource.ok => const Icon(Icons.check_rounded, color: Colors.green, size: 20),
                      EtatSource.echec => const Icon(Icons.close_rounded, color: Colors.redAccent, size: 20),
                      EtatSource.attente => Text('…', style: TextStyle(color: C.muted)),
                    }),
                    const SizedBox(width: 8),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.nom),
                      Text(l.etat == EtatSource.attente ? 'En attente' : l.etat == EtatSource.enCours ? 'En cours…' : l.detail, style: TextStyle(color: C.muted, fontSize: T.petit)),
                    ])),
                    Text(heureCourte(l.heure), style: TextStyle(color: C.muted, fontSize: T.petit)),
                  ]),
                ),
              BoutonPlein(service.enCours ? 'Mise à jour en cours…' : 'Actualiser maintenant', onTap: service.enCours ? null : surActualiser ?? () => service.lancer(raison: 'Manuel')),
            ]),
          );
        },
      );
}
