import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gallery_saver_plus/gallery_saver_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:teleprompter_camera_app/core/services/camera_service.dart';
import 'package:teleprompter_camera_app/features/teleprompter/domain/entities/teleprompter_settings.dart';
import 'package:teleprompter_camera_app/features/teleprompter/presentation/controllers/teleprompter_controller.dart';

final cameraServiceProvider = Provider<CameraService>((ref) {
  final service = CameraService();
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});

final cameraInitializationProvider = FutureProvider<void>((ref) async {
  final service = ref.read(cameraServiceProvider);
  await service.initialize();
});

class TeleprompterScreen extends ConsumerStatefulWidget {
  const TeleprompterScreen({super.key});

  @override
  ConsumerState<TeleprompterScreen> createState() =>
      _TeleprompterScreenState();
}

class _TeleprompterScreenState extends ConsumerState<TeleprompterScreen>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  bool _permissionsDenied = false;
  bool _isSaving = false;
  bool _isRecording = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    _requestPermissions();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _requestPermissions() async {
    final permissions = <Permission>[
      Permission.camera,
      Permission.microphone,
    ];

    if (Platform.isAndroid) {
      permissions.add(Permission.videos);
    } else if (Platform.isIOS) {
      permissions.add(Permission.photos);
    }

    final statuses = await permissions.request();

    final denied = statuses.values.any(
      (s) => s.isDenied || s.isPermanentlyDenied || s.isRestricted,
    );

    if (denied) {
      setState(() {
        _permissionsDenied = true;
      });
    } else {
      unawaited(ref.read(cameraInitializationProvider.future));
    }
  }

  void _onTick(Duration elapsed) {
    final state = ref.read(teleprompterControllerProvider);
    if (!state.isPlaying || state.isPaused) {
      _lastTick = elapsed;
      return;
    }

    if (!_scrollController.hasClients) {
      _lastTick = elapsed;
      return;
    }

    final delta = (elapsed - _lastTick).inMilliseconds / 1000.0;
    _lastTick = elapsed;

    if (delta <= 0) return;

    final distance = state.speed * delta;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentOffset = _scrollController.offset;

    if (currentOffset >= maxScroll) {
      ref
          .read(teleprompterControllerProvider.notifier)
          .togglePlay();
      return;
    }

    final targetOffset = (currentOffset + distance).clamp(0.0, maxScroll);
    _scrollController.jumpTo(targetOffset);
  }

  Future<void> _toggleRecording() async {
    final cameraService = ref.read(cameraServiceProvider);

    if (!cameraService.isInitialized) {
      _showSnackBar('Câmera ainda não inicializada.');
      return;
    }

    try {
      if (!_isRecording) {
        await cameraService.startRecording();
        setState(() {
          _isRecording = true;
        });
        final teleprompterNotifier =
            ref.read(teleprompterControllerProvider.notifier);
        final state = ref.read(teleprompterControllerProvider);
        if (!state.isPlaying) {
          teleprompterNotifier.togglePlay();
          _scrollController.jumpTo(0.0);
        }
      } else {
        final file = await cameraService.stopRecording();
        setState(() {
          _isRecording = false;
        });
        if (file != null) {
          await _saveVideoToGallery(file);
        } else {
          _showSnackBar('Nenhum arquivo de vídeo retornado.');
        }
      }
    } catch (e) {
      _showSnackBar('Erro ao controlar gravação: $e');
    }
  }

  Future<void> _saveVideoToGallery(XFile file) async {
    setState(() {
      _isSaving = true;
    });
    try {
      final success = await GallerySaver.saveVideo(file.path);
      if (success == true) {
        _showSnackBar('Vídeo salvo na galeria com sucesso.');
      } else {
        _showSnackBar('Falha ao salvar vídeo na galeria.');
      }
    } catch (e) {
      _showSnackBar('Erro ao salvar vídeo: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _showEditTextDialog() async {
    final notifier = ref.read(teleprompterControllerProvider.notifier);
    final currentText = ref.read(teleprompterControllerProvider).text;
    final controller = TextEditingController(text: currentText);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 4,
                width: 40,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Editar texto do teleprompter',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 8,
                minLines: 4,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Digite o seu script aqui...',
                  hintStyle: const TextStyle(color: Colors.white70),
                  filled: true,
                  fillColor: Colors.grey[850],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      notifier.updateText(controller.text.trim());
                      Navigator.of(ctx).pop();
                      _scrollController.jumpTo(0.0);
                    },
                    child: const Text('Salvar'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final teleprompterState = ref.watch(teleprompterControllerProvider);
    final cameraInit = ref.watch(cameraInitializationProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _buildCameraPreview(cameraInit),
            ),
            Positioned.fill(
              child: _buildTeleprompterOverlay(teleprompterState),
            ),
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: _buildTopBar(teleprompterState),
            ),
            Positioned(
              bottom: 8,
              left: 8,
              right: 8,
              child: _buildBottomControls(teleprompterState),
            ),
            if (_isSaving)
              Container(
                color: Colors.black54,
                child: const Center(
                  child: CircularProgressIndicator(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraPreview(AsyncValue<void> cameraInit) {
    if (_permissionsDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Permissões de câmera/microfone foram negadas.\n\n'
            'Ative nas configurações do sistema para usar o aplicativo.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    return cameraInit.when(
      data: (_) {
        final controller = ref.read(cameraServiceProvider).controller;
        if (controller == null || !controller.value.isInitialized) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }
        return CameraPreview(controller);
      },
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (e, _) => Center(
        child: Text(
          'Erro ao inicializar câmera:\n$e',
          style: const TextStyle(color: Colors.white),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildTeleprompterOverlay(TeleprompterSettings state) {
    final bgColor = Colors.black.withOpacity(state.backgroundOpacity);

    return IgnorePointer(
      ignoring: true,
      child: Align(
        alignment: Alignment.center,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 64),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Transform(
                alignment: Alignment.center,
                transform: state.isMirrored
                    ? Matrix4.rotationY(pi)
                    : Matrix4.identity(),
                child: Text(
                  state.text.isEmpty
                      ? 'Toque em "Editar texto" para adicionar seu script.'
                      : state.text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: state.fontSize,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(TeleprompterSettings state) {
    final isPlaying = state.isPlaying && !state.isPaused;

    return Row(
      children: [
        ElevatedButton.icon(
          onPressed: _showEditTextDialog,
          icon: const Icon(Icons.edit, size: 18),
          label: const Text('Editar texto'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.black.withOpacity(0.6),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isPlaying ? Colors.redAccent : Colors.grey[900],
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Icon(
                isPlaying ? Icons.circle : Icons.circle_outlined,
                color: Colors.white,
                size: 12,
              ),
              const SizedBox(width: 6),
              Text(
                isPlaying
                    ? 'Teleprompter em execução'
                    : (state.isPaused ? 'Teleprompter pausado' : 'Pronto'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomControls(TeleprompterSettings state) {
    final notifier = ref.read(teleprompterControllerProvider.notifier);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _roundIconButton(
              icon: Icons.cameraswitch,
              label: 'Alternar',
              onTap: () async {
                try {
                  await ref.read(cameraServiceProvider).switchCamera();
                } catch (e) {
                  _showSnackBar('Erro ao alternar câmera: $e');
                }
              },
            ),
            _recordButton(),
            _roundIconButton(
              icon: state.isMirrored ? Icons.flip_camera_android : Icons.flip,
              label: 'Espelhar',
              onTap: notifier.toggleMirror,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _roundIconButton(
              icon: Icons.fast_rewind,
              label: 'Vel -',
              onTap: notifier.decreaseSpeed,
            ),
            _roundIconButton(
              icon: state.isPaused ? Icons.play_arrow : Icons.pause,
              label: state.isPaused ? 'Retomar' : 'Pausar',
              onTap: () {
                if (state.isPaused) {
                  notifier.resume();
                } else {
                  notifier.pause();
                }
              },
            ),
            _roundIconButton(
              icon: Icons.fast_forward,
              label: 'Vel +',
              onTap: notifier.increaseSpeed,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _roundIconButton(
              icon: Icons.text_decrease,
              label: 'Fonte -',
              onTap: notifier.decreaseFontSize,
            ),
            _roundIconButton(
              icon: Icons.text_increase,
              label: 'Fonte +',
              onTap: notifier.increaseFontSize,
            ),
            _roundIconButton(
              icon: Icons.layers,
              label: 'Fundo',
              onTap: () {
                final current = state.backgroundOpacity;
                final values = [0.0, 0.2, 0.35, 0.5, 0.7];
                final currentIndex = values.indexWhere(
                  (v) => (v - current).abs() < 0.05,
                );
                final nextIndex =
                    currentIndex == -1 ? 0 : (currentIndex + 1) % values.length;
                notifier.setBackgroundOpacity(values[nextIndex]);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _recordButton() {
    return GestureDetector(
      onTap: _toggleRecording,
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: _isRecording ? 32 : 46,
                height: _isRecording ? 32 : 46,
                decoration: BoxDecoration(
                  color: _isRecording ? Colors.red : Colors.white,
                  borderRadius: BorderRadius.circular(
                    _isRecording ? 8 : 23,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _isRecording ? 'Parar' : 'Gravar',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _roundIconButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.65),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

