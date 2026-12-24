#!/bin/bash
# Makes an app that uses every addon of this repository: app-with-addons.sh FOLDER
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
flutter create --empty --platforms=android --org dev.pixavel --project-name addons "$1"
cd "$1"
{
  printf 'name: addons\npublish_to: none\nenvironment:\n  sdk: ">=3.12.0 <4.0.0"\ndependencies:\n  flutter:\n    sdk: flutter\n  firebase_core: any\n'
  for package in "$root"/addons/*; do printf '  %s:\n    path: %s\n' "$(basename "$package")" "$package"; done
  printf '  pixavel_kit:\n    path: %s/kit\ndependency_overrides:\n  pixavel:\n    path: %s\n  pixavel_kit:\n    path: %s/kit\n' "$root" "$root" "$root"
  printf 'flutter:\n  uses-material-design: true\n'
} > pubspec.yaml
cat > lib/main.dart <<'E'
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:pixavel_camera/pixavel_camera.dart';
import 'package:pixavel_kit/pixavel_kit.dart';
import 'package:pixavel_maps/pixavel_maps.dart';
import 'package:pixavel_push/pixavel_push.dart';
import 'package:pixavel_scanner/pixavel_scanner.dart';
import 'package:pixavel_video/pixavel_video.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  final kit = await PixavelKit.open(
    'https://shop.example.com',
    plugins: const [PixavelCamera(), PixavelMaps(appId: 'dev.pixavel.addons'), PixavelScanner(), PixavelVideo()],
  );
  unawaited(PixavelPush(kit).start());
  runApp(kit.app());
}
E
flutter pub get
dart analyze --no-fatal-warnings lib
