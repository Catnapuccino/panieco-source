/// Invitation de foyer : un seul texte (affiché en QR code ou copié) = code + adresse de l'appareil qui invite.
class Invitation {
  final String code;
  final String hote; // adresse Tailscale, avec port si différent de 8787
  const Invitation(this.code, this.hote);
}

String fabriquerInvitation(String code, String? hote) => 'PANIECO|$code|${hote ?? ''}';

/// Lit une invitation. Accepte aussi « CODE » + adresse saisis à la main séparés par un espace.
Invitation? lireInvitation(String texte) {
  final t = texte.trim();
  if (t.startsWith('PANIECO|')) {
    final p = t.split('|');
    if (p.length < 3 || p[1].trim().isEmpty) return null;
    return Invitation(p[1].trim().toUpperCase(), p[2].trim());
  }
  final m = RegExp(r'^([A-Za-z0-9]{4,12})[\s,;]+(\d{1,3}(?:\.\d{1,3}){3}(?::\d+)?)$').firstMatch(t);
  if (m != null) return Invitation(m.group(1)!.toUpperCase(), m.group(2)!);
  return null;
}
