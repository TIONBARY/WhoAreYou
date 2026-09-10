import 'package:flutter/widgets.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/business_card.dart';
import '../models/card_crop.dart';
import 'card_snapshot.dart';
import 'contact_guess.dart';

/// 명함에서 읽어 낸 글자와 그 자리.
class CardText {
  const CardText({this.lines = const [], this.boxes = const []});

  final List<ReadLine> lines;

  /// 줄마다의 글자 자리. 명함을 0~1로 본 좌표다. [lines]와 순서가 같다.
  ///
  /// 로고를 찾을 때 **글자가 있는 자리를 빼기 위해** 쓴다.
  final List<Rect> boxes;

  bool get isEmpty => lines.isEmpty;
}

/// 명함 사진에서 글자를 읽어낸다.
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
    // 펴는 데 실패했으면 원본이라도 읽어 본다. 그때는 글자 자리가 어긋나지만
    // 연락처 추측은 글자만 보므로 상관없다.
    final target = snapshot ?? imagePath;
    try {
      return guessContact((await readSnapshot(target)).lines);
    } finally {
      await CardSnapshot.dispose(snapshot);
    }
  }

  /// **이미 펴 놓은** 명함 그림에서 글자와 그 자리를 읽는다.
  ///
  /// 자리를 0~1로 되돌릴 때 [CardSnapshot]이 뽑는 크기를 전제한다.
  /// 다른 데서 만든 그림을 넣으면 [CardText.boxes]가 어긋나므로
  /// 반드시 [CardSnapshot.render]가 돌려준 경로를 넘길 것.
  static Future<CardText> readSnapshot(String snapshotPath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.korean);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(snapshotPath));
      final w = CardSnapshot.width.toDouble();
      final h = CardSnapshot.height.toDouble();

      final lines = <ReadLine>[];
      final boxes = <Rect>[];
      for (final block in result.blocks) {
        for (final line in block.lines) {
          final box = line.boundingBox;
          lines.add(ReadLine(line.text, height: box.height));
          boxes.add(Rect.fromLTRB(
            (box.left / w).clamp(0.0, 1.0),
            (box.top / h).clamp(0.0, 1.0),
            (box.right / w).clamp(0.0, 1.0),
            (box.bottom / h).clamp(0.0, 1.0),
          ));
        }
      }
      return CardText(lines: lines, boxes: boxes);
    } on Exception {
      return const CardText();
    } finally {
      await recognizer.close();
    }
  }
}
