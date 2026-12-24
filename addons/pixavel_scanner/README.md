# pixavel_scanner

Barcodes and QR codes for [Pixavel](https://pub.dev/packages/pixavel) pages.

```sh
flutter pub add pixavel_scanner
```

```dart
runPixavel('https://shop.example.com', plugins: const [PixavelScanner()]);
```

In an app with a host of your own, name it in `PixavelHost.plugins`. Then, in PHP:

```php
Ui::button('Scan')->scan('sku')                       // into state.sku

Ui::button('Find')->then(Action::scan(['ean13']))
```

Nothing after the scan happens when the person goes back without a code. A device with a scanner built in can
use that one: `PixavelScanner(open: (context, kinds) => myScanner.read())`.

iPhone: add `NSCameraUsageDescription` to `ios/Runner/Info.plist`. Android needs nothing.
