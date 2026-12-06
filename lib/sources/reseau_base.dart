class Blocage implements Exception {
  final String raison;
  Blocage(this.raison);
  @override
  String toString() => raison;
}

/// Page de test ou aperçu : remplace le vrai réseau.
typedef Telecharger = Future<String> Function(String url);

typedef TelechargerOctets = Future<List<int>> Function(String url);
