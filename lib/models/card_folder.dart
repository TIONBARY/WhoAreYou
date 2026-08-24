import 'package:flutter/material.dart';

/// 명함을 담아 두는 분류 폴더.
///
/// 명함 하나는 폴더 하나에만 들어간다. 어느 폴더에도 안 넣으면 '미분류'로 모인다.
/// 폴더에 이름을 다는 건 명함 텍스트와 다른 이야기다. 명함 자체는 여전히 사진뿐이고,
/// 폴더 이름은 사용자가 자기 서랍에 붙이는 라벨이다.
class CardFolder {
  const CardFolder({
    this.id,
    required this.name,
    this.color = 0xFF2E5BFF,
    this.sortOrder = 0,
    required this.createdAt,
  });

  final int? id;
  final String name;

  /// 폴더 칸에 쓰는 색.
  final int color;

  /// 목록에서의 순서. 같은 값이면 이름순으로 밀린다.
  final int sortOrder;

  final DateTime createdAt;

  Color get swatch => Color(color);

  CardFolder copyWith({
    int? id,
    String? name,
    int? color,
    int? sortOrder,
    DateTime? createdAt,
  }) {
    return CardFolder(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'color': color,
        'sort_order': sortOrder,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory CardFolder.fromMap(Map<String, Object?> map) {
    return CardFolder(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      color: (map['color'] as int?) ?? 0xFF2E5BFF,
      sortOrder: (map['sort_order'] as int?) ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch((map['created_at'] as int?) ?? 0),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is CardFolder && other.id == id && id != null);

  @override
  int get hashCode => id?.hashCode ?? identityHashCode(this);
}
