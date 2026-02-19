class TeleprompterSettings {
  final String text;
  final bool isPlaying;
  final bool isPaused;
  final double speed;
  final double fontSize;
  final bool isMirrored;
  final double backgroundOpacity;

  const TeleprompterSettings({
    required this.text,
    required this.isPlaying,
    required this.isPaused,
    required this.speed,
    required this.fontSize,
    required this.isMirrored,
    required this.backgroundOpacity,
  });

  factory TeleprompterSettings.initial() => const TeleprompterSettings(
        text:
            'Insira aqui o texto do seu script de teleprompter. '
            'A rolagem será automática durante a gravação.',
        isPlaying: false,
        isPaused: false,
        speed: 40.0,
        fontSize: 24.0,
        isMirrored: true,
        backgroundOpacity: 0.35,
      );

  TeleprompterSettings copyWith({
    String? text,
    bool? isPlaying,
    bool? isPaused,
    double? speed,
    double? fontSize,
    bool? isMirrored,
    double? backgroundOpacity,
  }) {
    return TeleprompterSettings(
      text: text ?? this.text,
      isPlaying: isPlaying ?? this.isPlaying,
      isPaused: isPaused ?? this.isPaused,
      speed: speed ?? this.speed,
      fontSize: fontSize ?? this.fontSize,
      isMirrored: isMirrored ?? this.isMirrored,
      backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
    );
  }
}

