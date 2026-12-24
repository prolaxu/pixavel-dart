/// `Action::scan()` for Pixavel: opens the camera and gives the page the code it reads.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pixavel/pixavel.dart';

class PixavelScanner extends PixavelPlugin {
  const PixavelScanner({this.title = 'Scan a code', this.open});

  final String title;

  /// Reads a code in a way of your own, such as with a scanner built into the device.
  final Future<String?> Function(BuildContext context, List<BarcodeFormat> kinds)? open;

  static const _kinds = {
    'qr': BarcodeFormat.qrCode,
    'ean13': BarcodeFormat.ean13,
    'ean8': BarcodeFormat.ean8,
    'code128': BarcodeFormat.code128,
    'code39': BarcodeFormat.code39,
    'upca': BarcodeFormat.upcA,
  };

  @override
  Map<String, UiActionHandler> get actions => {'scan': _scan};

  Future<Object?> _scan(UiCall call) async {
    final kinds = switch (call.value('kinds')) {
      final List names => [for (final name in names) ?_kinds[name]],
      _ => const <BarcodeFormat>[],
    };
    final code = await (open ?? _open)(call.context, kinds);
    // Went back without one, or the page is gone meanwhile.
    if (code == null || !call.isOpen) throw const UiStop();
    return code;
  }

  Future<String?> _open(BuildContext context, List<BarcodeFormat> kinds) => Navigator.of(
    context,
  ).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _ScanPage(title, kinds)));
}

class _ScanPage extends StatefulWidget {
  const _ScanPage(this.title, this.kinds);
  final String title;
  final List<BarcodeFormat> kinds;

  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  late final _camera = MobileScannerController(formats: widget.kinds);
  bool _isDone = false;

  @override
  void dispose() {
    unawaited(_camera.dispose());
    super.dispose();
  }

  /// The camera reads the same code many times a second, and one is enough.
  void _found(BarcodeCapture capture) {
    final code = capture.barcodes.map((code) => code.rawValue).nonNulls.where((code) => code.isNotEmpty).firstOrNull;
    if (code == null || _isDone || !mounted) return;
    _isDone = true;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [IconButton(onPressed: _camera.toggleTorch, icon: const Icon(Icons.flashlight_on), tooltip: 'Light')],
    ),
    body: MobileScanner(controller: _camera, onDetect: _found),
  );
}
