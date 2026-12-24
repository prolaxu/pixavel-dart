# pixavel_camera

Photos for [Pixavel](https://pub.dev/packages/pixavel) pages: taken here and now, or chosen, made smaller, and sent to your API.

```sh
flutter pub add pixavel_camera
```

```dart
runPixavel('https://shop.example.com', plugins: const [PixavelCamera()]);
```

In an app with a host of your own, name it in `PixavelHost.plugins`. Then, in PHP:

```php
Ui::photo('receipt')->required()
Ui::photo('photos', multiple: true)
```

The photo goes to `api/files` as `file`, or to the `to:` of the piece. What your API answers in `data`, such as
`id` and `url`, is what the page keeps. An app without this package shows a plain file field in its place.

iPhone: add `NSCameraUsageDescription` and `NSPhotoLibraryUsageDescription` to `ios/Runner/Info.plist`. Android needs nothing.

If `flutter build apk --release` stops with "Unexpected failure during lint analysis of ExifDataCopier.java", that
is Android's own lint crashing on the plugin that takes the photos. In `android/app/build.gradle.kts`, add inside `android { }`:

```kotlin
lint { checkReleaseBuilds = false }
```
