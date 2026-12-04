library;

/// Four frequency tiers mapped to confidence thresholds & burst tolerance.
enum StickerFrequency {
  off,
  rare,
  normal,
  active;

  static StickerFrequency parse(String? raw) {
    for (final StickerFrequency v in StickerFrequency.values) {
      if (v.name == raw) return v;
    }
    return StickerFrequency.normal;
  }
}

/// Pure-Dart sticker metadata profile with `useCount` signature tracking.
class StickerProfile {
  const StickerProfile({
    required this.id,
    required this.label,
    required this.meaning,
    this.filePath = '',
    this.useCount = 0,
  });

  final String id;
  final String label;
  final String meaning;
  final String filePath;
  final int useCount;

  String get effectiveMeaning =>
      meaning.trim().isNotEmpty ? meaning.trim() : label;

  StickerProfile copyWith({
    String? id,
    String? label,
    String? meaning,
    String? filePath,
    int? useCount,
  }) => StickerProfile(
    id: id ?? this.id,
    label: label ?? this.label,
    meaning: meaning ?? this.meaning,
    filePath: filePath ?? this.filePath,
    useCount: useCount ?? this.useCount,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'label': label,
    'meaning': meaning,
    'filePath': filePath,
    'useCount': useCount,
  };

  factory StickerProfile.fromJson(Map<String, dynamic> json) => StickerProfile(
    id: (json['id'] as String?) ?? '',
    label: (json['label'] as String?) ?? 'Sticker',
    meaning:
        (json['meaning'] as String?) ??
        (json['customMeaning'] as String?) ??
        (json['aiInterpretation'] as String?) ??
        '',
    filePath: (json['filePath'] as String?) ?? '',
    useCount: (json['useCount'] as num?)?.toInt() ?? 0,
  );
}

/// Output decision of [PragmaticStickerPlanner].
class StickerPlanDecision {
  const StickerPlanDecision({
    required this.frame,
    required this.mode,
    required this.act,
    required this.reason,
    required this.confidence,
    this.sticker,
  });

  const StickerPlanDecision.textOnly({
    this.frame = 'serious',
    this.act = '不发',
    this.reason = '',
    this.confidence = 0.0,
  }) : mode = 'text_only',
       sticker = null;

  final String frame;
  final String mode;
  final String act;
  final String reason;
  final double confidence;
  final StickerProfile? sticker;

  bool get isStickerOnly => mode == 'sticker_only' && sticker != null;
  bool get isTextAndSticker => mode == 'text_and_sticker' && sticker != null;
  bool get isTextOnly => !isStickerOnly && !isTextAndSticker;
}

/// Lightweight in-memory diagnostic snapshot of the latest planning pass.
class StickerDiagnostic {
  const StickerDiagnostic({
    required this.timestamp,
    required this.mode,
    required this.act,
    required this.confidence,
    required this.elapsedMs,
    required this.summary,
    this.matchedLabel,
  });

  final DateTime timestamp;
  final String mode;
  final String act;
  final double confidence;
  final int elapsedMs;
  final String summary;
  final String? matchedLabel;
}
