# Heartwood app (Flutter)

Android first. The platform folders are not in the repo yet; generate them once
Flutter is installed (this only adds missing files):

```
cd app
flutter create --platforms=android --org app.heartwood --project-name heartwood .
flutter pub get
flutter test
```

Planned stack (add each package when the code that needs it lands):
drift + SQLCipher for the encrypted local event log, `CustomPainter` for the tree,
our own seeded random-number generator, Open-Meteo for optional city air quality.
