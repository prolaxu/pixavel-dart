# pixavel_video

Videos for [Pixavel](https://pub.dev/packages/pixavel) pages.

```sh
flutter pub add pixavel_video
```

```dart
runPixavel('https://shop.example.com', plugins: const [PixavelVideo()]);
```

In an app with a host of your own, name it in `PixavelHost.plugins`. Then, in PHP:

```php
Ui::video('{{data.video_url}}')
```

Nothing is loaded before somebody taps it. It plays files and streams (`.mp4`, `.m3u8`) and no YouTube pages.
