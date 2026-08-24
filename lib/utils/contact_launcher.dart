import 'package:flutter/services.dart';

/// 기기의 '연락처 추가' 화면을 이름·번호가 채워진 채로 띄운다.
///
/// 연락처를 직접 쓰지 않는다. 시스템 화면을 열어 줄 뿐이라 `WRITE_CONTACTS` 권한이
/// 필요 없고, 저장을 누르는 것도 사용자다. 권한을 늘리지 않으려고 택한 방식이니
/// 연락처 패키지로 갈아타지 말 것.
class ContactLauncher {
  ContactLauncher._();

  static const _channel = MethodChannel('way/contacts');

  /// 성공하면 true. 연락처 앱이 없거나(에뮬레이터 등) 채널이 없으면 false.
  static Future<bool> insert({String? name, String? phone}) async {
    if ((name == null || name.trim().isEmpty) && (phone == null || phone.trim().isEmpty)) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('insert', {
        'name': name?.trim(),
        'phone': phone?.trim(),
      });
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // 안드로이드가 아닌 데서 돌린 경우.
      return false;
    }
  }
}
