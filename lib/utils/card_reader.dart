import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/business_card.dart';
import '../models/card_crop.dart';
import 'card_snapshot.dart';
import 'contact_guess.dart';

/// 명함 사진에서 이름과 휴대폰번호를 읽어낸다.
///
/// ML Kit 온디바이스 인식기를 쓴다. 사진이 서버로 나가지 않고 비행기 모드에서도 돌아간다.
/// 원본을 그대로 넣지 않고 [CardSnapshot]으로 명함 영역만 펴서 넣는다.
/// 배경과 기울기가 빠져서 인식률이 눈에 띄게 올라간다.
class CardReader {
  CardReader._();

  /// 앞면을 읽고, 모자라면 뒷면으로 메운다.
  /// 연락처가 뒷면에만 찍힌 명함이 흔해서 한쪽만 보면 놓친다.
  static Future<ContactGuess> readCard(BusinessCard card) async {
    var guess = const ContactGuess();

    if (card.hasFront) {
      guess = await read(card.frontImagePath!, card.frontCrop);
    }
    if (!guess.isComplete && card.hasBack) {
      guess = guess.fillFrom(await read(card.backImagePath!, card.backCrop));
    }
    return guess;
  }

  static Future<ContactGuess> read(String imagePath, CardCrop? crop) async {
    final snapshot = await CardSnapshot.render(imagePath, crop);
    // 펴는 데 실패했으면 원본이라도 읽어 본다.
    final target = snapshot ?? imagePath;

    final recognizer = TextRecognizer(script: TextRecognitionScript.korean);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(target));
      return guessContact([
        for (final block in result.blocks)
          for (final line in block.lines)
            ReadLine(line.text, height: line.boundingBox.height),
      ]);
    } on Exception {
      return const ContactGuess();
    } finally {
      await recognizer.close();
      await CardSnapshot.dispose(snapshot);
    }
  }
}
