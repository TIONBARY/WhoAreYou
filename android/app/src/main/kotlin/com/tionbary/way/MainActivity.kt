package com.tionbary.way

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.ContactsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 명함에서 읽은 이름·번호를 기기 연락처에 넣는 통로.
 *
 * 연락처를 직접 쓰지 않고 시스템 '연락처 추가' 화면을 채워서 띄우기만 한다.
 * 그래서 WRITE_CONTACTS 권한도, 연락처 패키지도 필요 없다. 저장을 누르는 건 사용자다.
 * 카메라 권한을 선언하지 않는 것과 같은 이유다. 권한을 늘리지 말 것.
 */
class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "insert" -> result.success(
                        openContactEditor(
                            call.argument<String>("name"),
                            call.argument<String>("phone"),
                        )
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun openContactEditor(name: String?, phone: String?): Boolean {
        val intent = Intent(ContactsContract.Intents.Insert.ACTION).apply {
            type = ContactsContract.RawContacts.CONTENT_TYPE
            if (!name.isNullOrBlank()) {
                putExtra(ContactsContract.Intents.Insert.NAME, name)
            }
            if (!phone.isNullOrBlank()) {
                putExtra(ContactsContract.Intents.Insert.PHONE, phone)
                putExtra(
                    ContactsContract.Intents.Insert.PHONE_TYPE,
                    ContactsContract.CommonDataKinds.Phone.TYPE_MOBILE,
                )
            }
        }
        // 연락처 앱이 없는 기기도 있다. resolveActivity는 패키지 가시성 선언을 따로 요구해서
        // 그냥 띄워 보고 없으면 실패로 돌려준다.
        return try {
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    private companion object {
        const val CHANNEL = "way/contacts"
    }
}
