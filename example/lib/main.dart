import 'package:flutter/material.dart';
import 'package:pixavel/pixavel.dart';

import 'shop_host.dart';

/// Start the server first, in pixavel-php:
///
///   php -S 0.0.0.0:8000 examples/shop/index.php
///
/// An Android emulator reaches it at 10.0.2.2:
///
///   flutter run --dart-define=SERVER=http://10.0.2.2:8000
const server = String.fromEnvironment(
  'SERVER',
  defaultValue: 'http://localhost:8000',
);

void main() =>
    runApp(PixavelApp(client: PixavelClient(ShopHost(Uri.parse(server)))));
