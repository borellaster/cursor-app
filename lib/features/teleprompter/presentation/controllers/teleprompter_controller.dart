import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teleprompter_camera_app/features/teleprompter/domain/entities/teleprompter_settings.dart';

class TeleprompterController extends Notifier<TeleprompterSettings> {
  @override
  TeleprompterSettings build() {
    return TeleprompterSettings.initial();
  }

  void updateText(String value) {
    state = state.copyWith(text: value);
  }

  void togglePlay() {
    if (!state.isPlaying) {
      state = state.copyWith(isPlaying: true, isPaused: false);
    } else {
      state = state.copyWith(isPlaying: false, isPaused: false);
    }
  }

  void pause() {
    if (state.isPlaying && !state.isPaused) {
      state = state.copyWith(isPaused: true);
    }
  }

  void resume() {
    if (state.isPlaying && state.isPaused) {
      state = state.copyWith(isPaused: false);
    }
  }

  void increaseSpeed() {
    final newSpeed = (state.speed + 10).clamp(10.0, 200.0);
    state = state.copyWith(speed: newSpeed);
  }

  void decreaseSpeed() {
    final newSpeed = (state.speed - 10).clamp(10.0, 200.0);
    state = state.copyWith(speed: newSpeed);
  }

  void increaseFontSize() {
    final newSize = (state.fontSize + 2).clamp(14.0, 60.0);
    state = state.copyWith(fontSize: newSize);
  }

  void decreaseFontSize() {
    final newSize = (state.fontSize - 2).clamp(14.0, 60.0);
    state = state.copyWith(fontSize: newSize);
  }

  void toggleMirror() {
    state = state.copyWith(isMirrored: !state.isMirrored);
  }

  void setBackgroundOpacity(double value) {
    state = state.copyWith(
      backgroundOpacity: value.clamp(0.0, 0.8),
    );
  }
}

final teleprompterControllerProvider =
    NotifierProvider<TeleprompterController, TeleprompterSettings>(
  TeleprompterController.new,
);

