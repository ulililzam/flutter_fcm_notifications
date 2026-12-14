# Contributing

Bug reports and pull requests are welcome. For a larger change, open an issue first.

## Setup

```bash
flutter pub get
flutter test
```

The example app needs your own Firebase project: see [example/README.md](example/README.md).

## Before opening a pull request

```bash
dart format lib test example/lib
flutter analyze lib test example/lib
flutter test
```

- Add a test for every bug fix and behavior change.
- Add a line to `CHANGELOG.md`.
- Never commit `google-services.json`, `GoogleService-Info.plist` or keys.

Behavior that only shows on a device (banners, permissions, background delivery) should be tried on a real one; say in the pull request which platforms you tried.
