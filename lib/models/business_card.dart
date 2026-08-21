import 'package:flutter/material.dart';

/// 명함 한 장. DB의 `cards` 테이블 1행과 1:1 대응한다.
class BusinessCard {
  final int? id;
  final String name;
  final String company;
  final String jobTitle;
  final String department;
  final String mobile;
  final String phone;
  final String fax;
  final String email;
  final String website;
  final String address;
  final String memo;
  final List<String> tags;

  /// 앱 문서 폴더에 복사해 둔 명함 앞/뒤 사진 경로. 없으면 자동 생성 디자인으로 그린다.
  final String? frontImagePath;
  final String? backImagePath;

  /// 사진이 없을 때 쓰는 카드 테마 색.
  final int accentColor;
  final bool favorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BusinessCard({
    this.id,
    required this.name,
    this.company = '',
    this.jobTitle = '',
    this.department = '',
    this.mobile = '',
    this.phone = '',
    this.fax = '',
    this.email = '',
    this.website = '',
    this.address = '',
    this.memo = '',
    this.tags = const [],
    this.frontImagePath,
    this.backImagePath,
    this.accentColor = 0xFF2E5BFF,
    this.favorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BusinessCard.empty() {
    final now = DateTime.now();
    return BusinessCard(name: '', createdAt: now, updatedAt: now);
  }

  Color get color => Color(accentColor);

  bool get hasFront => frontImagePath != null && frontImagePath!.isNotEmpty;
  bool get hasBack => backImagePath != null && backImagePath!.isNotEmpty;

  /// 리스트/아바타에 쓰는 한두 글자 이니셜.
  String get initials {
    final source = name.trim().isNotEmpty ? name.trim() : company.trim();
    if (source.isEmpty) return '?';
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length >= 2 && _isLatin(source)) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return source.characters.take(_isLatin(source) ? 2 : 1).toString().toUpperCase();
  }

  static bool _isLatin(String s) => RegExp(r'^[A-Za-z]').hasMatch(s);

  /// 이름이 비어 있으면 회사명으로 대신 표시한다.
  String get displayName => name.trim().isNotEmpty ? name.trim() : company.trim();

  String get subtitle {
    final parts = [company, department, jobTitle].where((e) => e.trim().isNotEmpty);
    return parts.join(' · ');
  }

  /// 검색 대상 문자열 묶음.
  String get searchBlob => [
        name,
        company,
        jobTitle,
        department,
        mobile,
        phone,
        email,
        website,
        address,
        memo,
        ...tags,
      ].join(' ').toLowerCase();

  BusinessCard copyWith({
    int? id,
    String? name,
    String? company,
    String? jobTitle,
    String? department,
    String? mobile,
    String? phone,
    String? fax,
    String? email,
    String? website,
    String? address,
    String? memo,
    List<String>? tags,
    String? frontImagePath,
    String? backImagePath,
    bool clearFront = false,
    bool clearBack = false,
    int? accentColor,
    bool? favorite,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BusinessCard(
      id: id ?? this.id,
      name: name ?? this.name,
      company: company ?? this.company,
      jobTitle: jobTitle ?? this.jobTitle,
      department: department ?? this.department,
      mobile: mobile ?? this.mobile,
      phone: phone ?? this.phone,
      fax: fax ?? this.fax,
      email: email ?? this.email,
      website: website ?? this.website,
      address: address ?? this.address,
      memo: memo ?? this.memo,
      tags: tags ?? this.tags,
      frontImagePath: clearFront ? null : (frontImagePath ?? this.frontImagePath),
      backImagePath: clearBack ? null : (backImagePath ?? this.backImagePath),
      accentColor: accentColor ?? this.accentColor,
      favorite: favorite ?? this.favorite,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'company': company,
        'job_title': jobTitle,
        'department': department,
        'mobile': mobile,
        'phone': phone,
        'fax': fax,
        'email': email,
        'website': website,
        'address': address,
        'memo': memo,
        'tags': tags.join(','),
        'front_image': frontImagePath,
        'back_image': backImagePath,
        'accent_color': accentColor,
        'favorite': favorite ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory BusinessCard.fromMap(Map<String, Object?> map) {
    final rawTags = (map['tags'] as String?) ?? '';
    return BusinessCard(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      company: (map['company'] as String?) ?? '',
      jobTitle: (map['job_title'] as String?) ?? '',
      department: (map['department'] as String?) ?? '',
      mobile: (map['mobile'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      fax: (map['fax'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      website: (map['website'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      memo: (map['memo'] as String?) ?? '',
      tags: rawTags.isEmpty
          ? const []
          : rawTags.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      frontImagePath: map['front_image'] as String?,
      backImagePath: map['back_image'] as String?,
      accentColor: (map['accent_color'] as int?) ?? 0xFF2E5BFF,
      favorite: ((map['favorite'] as int?) ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch((map['created_at'] as int?) ?? 0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch((map['updated_at'] as int?) ?? 0),
    );
  }
}
