# Changelog

## 0.2.0

- Open pages load again, or are drawn anew, as soon as the server says that something changed:
  `PixavelHost.listen`.
- Pages in the person's language: `PixavelHost.language`, and `speak()` for the app's own words.
- `PixavelHost.upload` sends a file for any widget, and `UiFile` is what it sends.
- A badge in a column is as wide as its word, and no longer as the page. Buttons can be `tonal`.
- A `Pixavel` can stand around a single page. The pages opened from there find it too.
- Maps, camera, scanner, video and push notifications, each in a package of its own under `addons/`.

## 0.1.0

First version of Pixavel. It replaces the earlier FlutterPHP and flutter-kit code and is not
compatible with it.

With tables, slides, charts, uploads that show how far they are, and signing in with tokens that are
renewed. `kit/` is a package of its own, `pixavel_kit`.
