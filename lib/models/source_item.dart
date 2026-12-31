class SourceDirectoryItem {
  const SourceDirectoryItem({
    required this.id,
    required this.name,
    required this.domain,
    required this.baseUrl,
    this.badgeColorValue = 0xFF334E68,
    this.iconLetter = 'S',
    this.isFavorite = false,
    this.isCustom = false,
    this.isHidden = false,
    this.language = 'en',
  });

  final String id;
  final String name;
  final String domain;
  final String baseUrl;
  final int badgeColorValue;
  final String iconLetter;
  final bool isFavorite;
  final bool isCustom;
  final bool isHidden;
  final String language;

  SourceDirectoryItem copyWith({
    String? name,
    String? domain,
    String? baseUrl,
    int? badgeColorValue,
    String? iconLetter,
    bool? isFavorite,
    bool? isCustom,
    bool? isHidden,
    String? language,
  }) =>
      SourceDirectoryItem(
        id: id,
        name: name ?? this.name,
        domain: domain ?? this.domain,
        baseUrl: baseUrl ?? this.baseUrl,
        badgeColorValue: badgeColorValue ?? this.badgeColorValue,
        iconLetter: iconLetter ?? this.iconLetter,
        isFavorite: isFavorite ?? this.isFavorite,
        isCustom: isCustom ?? this.isCustom,
        isHidden: isHidden ?? this.isHidden,
        language: language ?? this.language,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'domain': domain,
        'baseUrl': baseUrl,
        'badgeColorValue': badgeColorValue,
        'iconLetter': iconLetter,
        'isFavorite': isFavorite,
        'isCustom': isCustom,
        'isHidden': isHidden,
        'language': language,
      };

  factory SourceDirectoryItem.fromJson(Map<String, dynamic> json) =>
      SourceDirectoryItem(
        id: json['id'] as String? ?? 'src-0',
        name: json['name'] as String? ?? 'Source',
        domain: json['domain'] as String? ?? '',
        baseUrl: json['baseUrl'] as String? ?? '',
        badgeColorValue: (json['badgeColorValue'] as num?)?.toInt() ?? 0xFF334E68,
        iconLetter: json['iconLetter'] as String? ?? 'S',
        isFavorite: json['isFavorite'] as bool? ?? false,
        isCustom: json['isCustom'] as bool? ?? false,
        isHidden: json['isHidden'] as bool? ?? false,
        language: json['language'] as String? ?? 'en',
      );
}
