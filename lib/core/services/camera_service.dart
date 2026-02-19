import 'package:camera/camera.dart';

class CameraService {
  List<CameraDescription> _availableCameras = [];
  CameraController? _controller;
  int _currentCameraIndex = 0;
  bool _initializing = false;

  bool get isInitialized => _controller?.value.isInitialized ?? false;
  bool get isRecording => _controller?.value.isRecordingVideo ?? false;
  CameraController? get controller => _controller;

  Future<void> initialize() async {
    if (_initializing) return;
    _initializing = true;
    try {
      _availableCameras = await availableCameras();

      if (_availableCameras.isEmpty) {
        throw CameraException(
          'no_cameras',
          'Nenhuma câmera disponível neste dispositivo.',
        );
      }

      _currentCameraIndex = _availableCameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      if (_currentCameraIndex == -1) _currentCameraIndex = 0;

      await _initControllerForIndex(_currentCameraIndex);
    } finally {
      _initializing = false;
    }
  }

  Future<void> _initControllerForIndex(int index) async {
    final description = _availableCameras[index];

    final previous = _controller;
    _controller = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: true,
    );

    try {
      await _controller!.initialize();
    } catch (e) {
      _controller = previous;
      rethrow;
    }

    await previous?.dispose();
  }

  Future<void> switchCamera() async {
    if (_availableCameras.isEmpty) return;

    _currentCameraIndex =
        (_currentCameraIndex + 1) % _availableCameras.length;
    await _initControllerForIndex(_currentCameraIndex);
  }

  Future<void> startRecording() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      throw CameraException(
        'not_initialized',
        'Câmera não inicializada para iniciar gravação.',
      );
    }
    if (ctrl.value.isRecordingVideo) return;

    await ctrl.startVideoRecording();
  }

  Future<XFile?> stopRecording() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      throw CameraException(
        'not_initialized',
        'Câmera não inicializada para parar gravação.',
      );
    }
    if (!ctrl.value.isRecordingVideo) return null;

    final file = await ctrl.stopVideoRecording();
    return file;
  }

  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }
}

