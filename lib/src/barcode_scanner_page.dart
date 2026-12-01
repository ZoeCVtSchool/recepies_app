import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'white_box_logic.dart';

class BarcodeScannerPage extends StatefulWidget {
  const BarcodeScannerPage({super.key});

  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage> {
  bool _completed = false;
  bool _showedUnsupportedCode = false;

  void _onDetect(BarcodeCapture capture) {
    if (_completed) return;

    String? value;
    for (final barcode in capture.barcodes) {
      value = normalizeFoodBarcode(barcode.rawValue);
      if (value != null) break;
    }

    if (value == null) {
      if (!_showedUnsupportedCode) {
        _showedUnsupportedCode = true;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enfoca un código EAN/UPC de 8 a 14 dígitos.'),
          ),
        );
      }
      return;
    }

    _completed = true;
    Navigator.of(context).pop(value);
  }

  Widget _buildCameraError(BuildContext context, MobileScannerException error) {
    final message = switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied => 'Permite el acceso a la cámara en los ajustes de la aplicación y vuelve a intentarlo.',
      MobileScannerErrorCode.unsupported =>
        'Este dispositivo o navegador no ofrece una cámara compatible.',
      _ => 'No se pudo iniciar la cámara: ${error.errorCode.message}',
    };

    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Escanear alimento'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(onDetect: _onDetect, errorBuilder: _buildCameraError),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 280,
                height: 150,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 20,
            right: 20,
            bottom: 24,
            child: IgnorePointer(
              child: Text(
                'Centra el código de barras dentro del recuadro.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  backgroundColor: Colors.black54,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
