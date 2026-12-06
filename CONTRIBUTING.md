# Contribuer à Panieco

Merci de votre aide ! Panieco compare les prix des courses, sur Android et Windows (Flutter).

## Signaler un problème ou proposer une idée

Ouvrez une « issue » en précisant la version de Panieco, l'appareil (Android ou Windows), ce que vous avez fait, ce que vous attendiez et ce qui s'est passé.

Avant de joindre une capture, un ticket de caisse ou un journal, **retirez vos données personnelles** (nom, adresse, numéro de carte, code du foyer).

## Préparer le projet

- Flutter 3.50 ou plus récent (canal stable)
- Pour Android : Android Studio et le SDK Android. La version du NDK est indiquée dans `android/app/build.gradle.kts`.
- Pour Windows : Visual Studio avec « Développement desktop en C++ ». La lecture de tickets utilise [Tesseract](https://github.com/tesseract-ocr/tesseract), à installer sur votre PC.

```
flutter pub get
flutter test
flutter run
```

Sans la clé de signature officielle (qui n'est pas dans le dépôt), la compilation Android utilise une clé de test. Un APK ainsi compilé ne peut pas remplacer la version officielle sans la désinstaller.

## Proposer une modification

1. Pour un changement important, ouvrez d'abord une issue pour en parler.
2. Créez une branche à partir de `main`.
3. Faites un petit changement à la fois, avec un test quand c'est possible.
4. Vérifiez que `flutter test` réussit.
5. Ouvrez une « pull request » qui explique le changement et comment vous l'avez essayé.

## Règles du projet

- L'interface, les commentaires et les messages sont en français simple.
- Les données restent sur l'appareil : pas de compte, pas de publicité, pas de suivi.
- Les prix viennent uniquement de sources publiques, sans contourner de protection ni de `robots.txt`.
- Aucune donnée réelle dans les tests ou les captures : inventez les noms, adresses et tickets.
- Aucun mot de passe, clé ou jeton dans le code.

## Licence

En contribuant, vous acceptez que votre contribution soit publiée sous la licence PolyForm Noncommercial 1.0.0 du projet (fichier `LICENSE`) : usage non commercial seulement, revente interdite.
