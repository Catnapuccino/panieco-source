/// Une offre lue sur le site d'une enseigne.
class Offre {
  final String libelle;
  final double prix;
  final String paquet;
  final DateTime? fin;
  final DateTime? debut;
  final String? url; // page du produit sur le site de l'enseigne, quand elle est connue
  const Offre(this.libelle, this.prix, {this.paquet = '', this.fin, this.debut, this.url});
}

String decoderHtml(String s) => s.replaceAll('&quot;', '"').replaceAll('&#34;', '"').replaceAll('&#39;', "'").replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');

DateTime? jourDe(dynamic v) {
  if (v == null) return null;
  final d = v is num ? DateTime.fromMillisecondsSinceEpoch((v < 1e11 ? v * 1000 : v).toInt()) : DateTime.tryParse(v.toString());
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

bool plusieursProduits(String t) => RegExp(r'2e |deuxi[eè]me|les \d+ produits|lot de', caseSensitive: false).hasMatch(t);

/// Adresse https complète d'un lien (relatif ou absolu) lu sur un site ; null si ce n'est pas un lien web sûr.
String? urlAbsolue(String base, Object? v) {
  final t = (v ?? '').toString().trim();
  if (t.isEmpty) return null;
  final u = Uri.tryParse(t.startsWith('http') ? t : Uri.parse(base).resolve(t).toString());
  return u != null && u.scheme == 'https' && u.host.isNotEmpty ? u.toString() : null;
}
