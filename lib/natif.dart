import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Fonctions propres à Android (notification, widget de la Liste). Sur PC et dans les aperçus : sans effet.
class Natif {
  static const _canal = MethodChannel('fr.panieco/natif');
  static bool get dispo => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Notification Android (demande l'autorisation la première fois). Retourne false si impossible.
  static Future<bool> notifier(String titre, String texte) async {
    if (!dispo) return false;
    try {
      return await _canal.invokeMethod<bool>('notifier', {'titre': titre, 'texte': texte}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Active ou coupe la tâche quotidienne d'arrière-plan.
  static Future<void> planifier(bool activer) async {
    if (!dispo) return;
    try {
      await _canal.invokeMethod('planifier', {'activer': activer});
    } catch (_) {}
  }

  /// Dictée vocale : ouvre la reconnaissance vocale d'Android, retourne le texte compris (ou null).
  static Future<String?> dicter() async {
    if (!dispo) return null;
    try {
      return await _canal.invokeMethod<String>('dicter');
    } catch (_) {
      return null;
    }
  }

  /// Met à jour le widget de l'écran d'accueil avec les articles restant à acheter.
  static Future<void> majWidget(List<String> lignes, int total) async {
    if (!dispo) return;
    try {
      await _canal.invokeMethod('widget', {'lignes': lignes.join('\n'), 'total': total});
    } catch (_) {}
  }
}

/// Texte du widget : articles à acheter (cochés dans la Liste), par rayon, limité pour tenir sur l'écran d'accueil.
List<String> lignesWidget(List<(String rayon, String nom, bool aAcheter)> articles, {int max = 12}) {
  final restants = [for (final a in articles) if (a.$3) a];
  final out = <String>[];
  String? dernier;
  for (final a in restants) {
    if (out.length >= max) break;
    if (a.$1 != dernier) {
      out.add('— ${a.$1}');
      dernier = a.$1;
    }
    out.add('• ${a.$2}');
  }
  if (restants.length > out.where((l) => l.startsWith('•')).length) out.add('…');
  return out;
}
