import 'package:pixavel_kit/pixavel_kit.dart';

/// Start the server first, in pixavel-php:
///
///   php -S 0.0.0.0:8000 examples/store/index.php
///
/// An Android emulator reaches it at 10.0.2.2:
///
///   flutter run --dart-define=SERVER=http://10.0.2.2:8000
void main() => runPixavel(const String.fromEnvironment('SERVER', defaultValue: 'http://localhost:8000'));
