import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/site_links.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/tokens.dart';
import 'classified.dart';

/// Scan the QR code printed next to a question in a classified book and
/// watch its solution (owner, 2026-12-11). The book's codes are links like
/// `https://loaymotawie.com/q/<code>`; anything else gets a friendly word.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _opening = false;
  String? _notice;

  @override
  void dispose() {
    // As mobile_scanner's own example: the page goes first, then the camera
    // is stopped and released (not awaited: dispose cannot wait).
    super.dispose();
    unawaited(_controller.dispose());
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_opening) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      // A link to the site (a lesson's attendance QR, a registration link)
      // opens its page; a classified book's QR, link or bare code, its clip.
      final code = qrCodeFrom(raw);
      final route = appRouteFor(raw) ?? (code == null ? null : '/q/$code');
      if (route == null || route == '/') {
        setState(
          () => _notice = "That QR code isn't one of Mr. Loay's. Point at the "
              "code next to a book's question, or the attendance code on "
              "your teacher's screen.",
        );
        return;
      }
      _opening = true;
      await _controller.stop();
      if (!mounted) return;
      // The scanner page gives way to what it opened; Back returns where
      // the student was before scanning.
      await Navigator.of(context).pushReplacementNamed(route);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final side = MediaQuery.sizeOf(context).shortestSide * 0.68;
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(),
        leadingWidth: 64,
        actions: [
          IconButton(
            tooltip: 'Torch',
            color: Colors.white,
            onPressed: _controller.toggleTorch,
            icon: const Icon(Icons.flashlight_on_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _ScannerError(error: error),
          ),
          // The frame to aim with; the camera reads the whole view anyway.
          IgnorePointer(
            child: Center(
              child: Container(
                width: side,
                height: side,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white, width: 3),
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: MediaQuery.paddingOf(context).bottom + 32,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Scan a QR code',
                    textAlign: TextAlign.center,
                    style: text.titleMedium?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _notice ??
                        'Point the camera at a question\'s code in your '
                            'classified book, or the attendance code on your '
                            'teacher\'s screen.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: _notice == null ? Colors.white70 : t.warning.line,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // For a camera that will not focus on the teacher's screen.
                  TextButton(
                    key: const Key('scan-type-code'),
                    onPressed: () =>
                        Navigator.of(context).pushReplacementNamed('/attend'),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    child: const Text('Attendance? Type the code instead'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerError extends StatelessWidget {
  const _ScannerError({required this.error});
  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    final text = Theme.of(context).textTheme;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white70,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                denied
                    ? 'The camera is off for this app'
                    : 'The camera could not start',
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                denied
                    ? 'Allow the camera in Settings to scan QR codes for '
                        'attendance and your classified book.'
                    : 'Close this page and try again.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
