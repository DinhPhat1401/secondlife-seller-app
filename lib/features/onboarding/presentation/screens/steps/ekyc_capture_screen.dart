import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../../core/theme/app_colors.dart';

enum EkycCaptureKind { idFront, idBack, selfie }

class EkycCaptureScreen extends StatefulWidget {
  const EkycCaptureScreen({super.key, required this.kind});

  final EkycCaptureKind kind;

  @override
  State<EkycCaptureScreen> createState() => _EkycCaptureScreenState();
}

class _EkycCaptureScreenState extends State<EkycCaptureScreen> {
  CameraController? _controller;
  final GlobalKey _viewportKey = GlobalKey();
  File? _selectedImage;
  bool _initializing = true;
  bool _takingPicture = false;
  bool _flashEnabled = false;
  String? _cameraError;

  bool get _isSelfie => widget.kind == EkycCaptureKind.selfie;

  String get _title => switch (widget.kind) {
    EkycCaptureKind.idFront => 'CCCD mặt trước',
    EkycCaptureKind.idBack => 'CCCD mặt sau',
    EkycCaptureKind.selfie => 'Ảnh chân dung',
  };

  String get _instruction => switch (widget.kind) {
    EkycCaptureKind.idFront =>
      'Đặt toàn bộ mặt trước CCCD vào khung, giữ máy thẳng và tránh ánh sáng lóa.',
    EkycCaptureKind.idBack =>
      'Đặt toàn bộ mặt sau CCCD vào khung. Đảm bảo chữ và mã QR rõ nét, không mất góc.',
    EkycCaptureKind.selfie =>
      'Đưa khuôn mặt vào giữa khung oval, nhìn thẳng, đủ sáng và không che khuất khuôn mặt.',
  };

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    setState(() {
      _initializing = true;
      _cameraError = null;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException(
          'NoCamera',
          'Không tìm thấy camera trên thiết bị.',
        );
      }

      final preferredDirection = _isSelfie
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == preferredDirection,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _cameraError =
            error.description ??
            'Không thể mở camera. Vui lòng kiểm tra quyền camera.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _cameraError = 'Không thể mở camera. Bạn có thể chọn ảnh từ thư viện.';
      });
    }
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _takingPicture) {
      return;
    }
    setState(() => _takingPicture = true);
    try {
      final image = await controller.takePicture();
      final croppedImage = await _cropToGuide(
        File(image.path),
        cameraCapture: true,
      );
      if (!mounted) return;
      setState(() {
        _selectedImage = croppedImage;
        _takingPicture = false;
      });
    } on CameraException {
      if (!mounted) return;
      setState(() => _takingPicture = false);
      _showMessage('Chụp ảnh chưa thành công. Vui lòng thử lại.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _takingPicture = false);
      _showMessage('Không thể cắt ảnh theo khung. Vui lòng chụp lại.');
    }
  }

  Future<void> _chooseFromGallery() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 95,
      );
      if (!mounted || image == null) return;
      final croppedImage = await _cropToGuide(File(image.path));
      if (!mounted) return;
      setState(() => _selectedImage = croppedImage);
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Không thể mở thư viện ảnh. Vui lòng kiểm tra quyền truy cập.',
        );
      }
    }
  }

  Future<File> _cropToGuide(File source, {bool cameraCapture = false}) async {
    final sourceImage = img.decodeImage(await source.readAsBytes());
    if (sourceImage == null) throw const FormatException('Invalid image data');
    final orientedImage = img.bakeOrientation(sourceImage);
    final viewportSize = _viewportKey.currentContext?.size;
    if (viewportSize == null || viewportSize.isEmpty) {
      throw StateError('Capture frame is not available');
    }

    final frame = _CaptureMaskPainter.frameRect(viewportSize, _isSelfie);
    late final int cropX;
    late final int cropY;
    late final int cropWidth;
    late final int cropHeight;

    if (cameraCapture) {
      // Camera preview uses a cover layout. Map the visible guide rectangle
      // back to pixels in the oriented full-resolution camera image.
      final scale = math.max(
        viewportSize.width / orientedImage.width,
        viewportSize.height / orientedImage.height,
      );
      final renderedWidth = orientedImage.width * scale;
      final renderedHeight = orientedImage.height * scale;
      final offsetX = (viewportSize.width - renderedWidth) / 2;
      final offsetY = (viewportSize.height - renderedHeight) / 2;
      cropX = ((frame.left - offsetX) / scale).floor().clamp(
        0,
        orientedImage.width - 1,
      );
      cropY = ((frame.top - offsetY) / scale).floor().clamp(
        0,
        orientedImage.height - 1,
      );
      final right = ((frame.right - offsetX) / scale).ceil().clamp(
        cropX + 1,
        orientedImage.width,
      );
      final bottom = ((frame.bottom - offsetY) / scale).ceil().clamp(
        cropY + 1,
        orientedImage.height,
      );
      cropWidth = right - cropX;
      cropHeight = bottom - cropY;
    } else {
      // Gallery images have no camera overlay to map, so center-crop to the
      // exact guide aspect ratio before showing the confirmation preview.
      final targetAspect = frame.width / frame.height;
      final sourceAspect = orientedImage.width / orientedImage.height;
      if (sourceAspect > targetAspect) {
        cropHeight = orientedImage.height;
        cropWidth = (cropHeight * targetAspect).round().clamp(
          1,
          orientedImage.width,
        );
        cropX = (orientedImage.width - cropWidth) ~/ 2;
        cropY = 0;
      } else {
        cropWidth = orientedImage.width;
        cropHeight = (cropWidth / targetAspect).round().clamp(
          1,
          orientedImage.height,
        );
        cropX = 0;
        cropY = (orientedImage.height - cropHeight) ~/ 2;
      }
    }

    final cropped = img.copyCrop(
      orientedImage,
      x: cropX,
      y: cropY,
      width: cropWidth,
      height: cropHeight,
    );
    final temporaryDirectory = await getTemporaryDirectory();
    final output = File(
      '${temporaryDirectory.path}${Platform.pathSeparator}'
      'ekyc_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    final bytes = Uint8List.fromList(img.encodeJpg(cropped, quality: 95));
    await output.writeAsBytes(bytes, flush: true);
    return output;
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      final next = !_flashEnabled;
      await controller.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flashEnabled = next);
    } on CameraException {
      if (mounted) _showMessage('Camera trên thiết bị không hỗ trợ đèn flash.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          key: _viewportKey,
          fit: StackFit.expand,
          children: [
            if (_selectedImage != null)
              Image.file(_selectedImage!, fit: BoxFit.contain)
            else if (controller != null && controller.value.isInitialized)
              CameraPreview(controller)
            else
              const ColoredBox(color: Colors.black),
            if (_selectedImage == null) _CaptureMask(isSelfie: _isSelfie),
            Column(
              children: [
                _buildTopBar(),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Text(
                    _selectedImage == null
                        ? _instruction
                        : 'Kiểm tra ảnh và xác nhận nếu ảnh rõ, đủ góc.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (_initializing)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 20),
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                else if (_cameraError != null && _selectedImage == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      _cameraError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                _buildBottomControls(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            tooltip: 'Đóng camera',
          ),
          Expanded(
            child: Text(
              _title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
          IconButton(
            onPressed: _selectedImage == null && !_initializing
                ? _toggleFlash
                : null,
            icon: Icon(
              _flashEnabled ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              color: Colors.white,
            ),
            tooltip: _flashEnabled ? 'Tắt đèn flash' : 'Bật đèn flash',
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls() {
    if (_selectedImage != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _selectedImage = null),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Chọn lại'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(_selectedImage),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Dùng ảnh này'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
      child: Row(
        children: [
          IconButton.filledTonal(
            onPressed: _chooseFromGallery,
            icon: const Icon(Icons.photo_library_outlined),
            tooltip: 'Chọn ảnh từ thư viện',
          ),
          const Spacer(),
          GestureDetector(
            onTap: !_initializing && _cameraError == null ? _takePicture : null,
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: Center(
                child: _takingPicture
                    ? const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
              ),
            ),
          ),
          const Spacer(),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _CaptureMask extends StatelessWidget {
  const _CaptureMask({required this.isSelfie});

  final bool isSelfie;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _CaptureMaskPainter(isSelfie: isSelfie));
  }
}

class _CaptureMaskPainter extends CustomPainter {
  const _CaptureMaskPainter({required this.isSelfie});

  final bool isSelfie;

  static Rect frameRect(Size size, bool isSelfie) {
    final centerY = size.height * 0.49;
    final width = isSelfie ? size.width * 0.70 : size.width * 0.86;
    final height = isSelfie
        ? size.height * 0.48
        : (width / 1.586).clamp(120.0, size.height * 0.37).toDouble();
    return Rect.fromCenter(
      center: Offset(size.width / 2, centerY),
      width: width,
      height: height,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final frame = frameRect(size, isSelfie);
    final Path shape;
    if (isSelfie) {
      shape = Path()..addOval(frame);
    } else {
      shape = Path()
        ..addRRect(RRect.fromRectAndRadius(frame, const Radius.circular(14)));
    }

    final shade = Path()..fillType = PathFillType.evenOdd;
    shade.addRect(Offset.zero & size);
    shade.addPath(shape, Offset.zero);
    canvas.drawPath(
      shade,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );

    canvas.drawPath(
      shape,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _CaptureMaskPainter oldDelegate) =>
      oldDelegate.isSelfie != isSelfie;
}
