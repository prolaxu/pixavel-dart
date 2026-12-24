# pixavel_maps

Maps for [Pixavel](https://pub.dev/packages/pixavel) pages, drawn with flutter_map. No key is needed.

```sh
flutter pub add pixavel_maps
```

```dart
runPixavel('https://shop.example.com', plugins: const [PixavelMaps(appId: 'com.example.shop')]);
```

In an app with a host of your own, name it in `PixavelHost.plugins`. Then, in PHP:

```php
Ui::map('data.shops')->opens('shop', ['id' => '{{event.id}}'])   // each with lat and lng

Ui::place('address', near: [27.7, 85.3])->required()             // keeps {lat, lng}
```

The pictures come from OpenStreetMap, whose servers are free for small apps only and may refuse a busy one. For
more, name a provider of your own in `tiles` and `credit`.
