import 'package:flutter/material.dart';

import 'back_design.dart';
import 'card_crop.dart';

/// 명함 한 장. DB의 `cards` 테이블 1행과 1:1 대응한다.
///
/// 이 앱은 명함을 **사진으로만** 담는다. 이름·연락처 같은 텍스트는 들고 있지 않다.
/// 명함을 구분하는 건 사진 자체고, 목록도 사진을 보고 고른다.
///
/// 딱 하나 예외가 [backDesign]이다. 앞면만 있는 명함의 뒷면을 그려 주려고 회사명을
/// 들고 있는데, 이건 **그림을 그리기 위한 값**이지 명함 정보가 아니다.
/// 검색·정렬에 쓰지 말 것. 그쪽으로 한 발 들이면 텍스트 입력이 통째로 돌아온다.
class BusinessCard {
  final int? id;

  /// 앱 문서 폴더에 복사해 둔 명함 앞/뒤 사진 경로.
  final String? frontImagePath;
  final String? backImagePath;

  /// 사진 안에서 명함이 차지하는 네 모서리. 사진은 원본 그대로 두고 이 좌표로 잘라 편다.
  /// null이면 영역을 안 잡은 사진(이 기능 이전에 저장한 것)이라 사진 전체를 쓴다.
  final CardCrop? frontCrop;
  final CardCrop? backCrop;

  /// 뒷면 사진이 없을 때 앱이 그려 줄 뒷면. null이면 카드 색 빈 면이다.
  /// 뒷면 사진이 있으면 사진이 이긴다.
  final BackDesign? backDesign;

  /// 사진이 없는 면과 카드 옆면(두께)에 쓰는 색.
  final int accentColor;

  /// 담겨 있는 분류 폴더. null이면 '미분류'다.
  final int? folderId;

  final bool favorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BusinessCard({
    this.id,
    this.frontImagePath,
    this.backImagePath,
    this.frontCrop,
    this.backCrop,
    this.backDesign,
    this.accentColor = 0xFF2E5BFF,
    this.folderId,
    this.favorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BusinessCard.empty() {
    final now = DateTime.now();
    return BusinessCard(createdAt: now, updatedAt: now);
  }

  Color get color => Color(accentColor);

  bool get hasFront => frontImagePath != null && frontImagePath!.isNotEmpty;
  bool get hasBack => backImagePath != null && backImagePath!.isNotEmpty;

  /// 사진이 한 장도 없으면 저장할 게 없는 카드다.
  bool get hasPhoto => hasFront || hasBack;

  /// 뒷면에 사진 대신 그려 줄 면이 있는지. 사진이 있으면 사진이 이긴다.
  bool get hasDesignedBack => !hasBack && backDesign != null;

  BusinessCard copyWith({
    int? id,
    String? frontImagePath,
    String? backImagePath,
    CardCrop? frontCrop,
    CardCrop? backCrop,
    bool clearFront = false,
    bool clearBack = false,
    BackDesign? backDesign,
    bool clearBackDesign = false,
    int? accentColor,
    int? folderId,
    bool clearFolder = false,
    bool? favorite,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BusinessCard(
      id: id ?? this.id,
      frontImagePath: clearFront ? null : (frontImagePath ?? this.frontImagePath),
      backImagePath: clearBack ? null : (backImagePath ?? this.backImagePath),
      // 사진이 빠지면 딸린 영역도 같이 없어져야 한다.
      frontCrop: clearFront ? null : (frontCrop ?? this.frontCrop),
      backCrop: clearBack ? null : (backCrop ?? this.backCrop),
      // 그려 둔 뒷면은 사진과 딸린 관계가 아니라서 clearBack에 끌려가지 않는다.
      // 뒷면 사진을 지우면 그려 둔 뒷면이 다시 드러난다.
      backDesign: clearBackDesign ? null : (backDesign ?? this.backDesign),
      accentColor: accentColor ?? this.accentColor,
      // 미분류로 빼는 건 null을 넘겨서는 안 되고 clearFolder로 분명히 말해야 한다.
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      favorite: favorite ?? this.favorite,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'front_image': frontImagePath,
        'back_image': backImagePath,
        'front_crop': frontCrop?.encode() ?? '',
        'back_crop': backCrop?.encode() ?? '',
        'back_design': backDesign?.encode() ?? '',
        'accent_color': accentColor,
        'folder_id': folderId,
        'favorite': favorite ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory BusinessCard.fromMap(Map<String, Object?> map) {
    return BusinessCard(
      id: map['id'] as int?,
      frontImagePath: map['front_image'] as String?,
      backImagePath: map['back_image'] as String?,
      frontCrop: CardCrop.parse(map['front_crop'] as String?),
      backCrop: CardCrop.parse(map['back_crop'] as String?),
      backDesign: BackDesign.parse(map['back_design'] as String?),
      accentColor: (map['accent_color'] as int?) ?? 0xFF2E5BFF,
      folderId: map['folder_id'] as int?,
      favorite: ((map['favorite'] as int?) ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch((map['created_at'] as int?) ?? 0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch((map['updated_at'] as int?) ?? 0),
    );
  }
}
