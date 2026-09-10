import '../models/back_design.dart';
import '../models/business_card.dart';
import '../models/card_crop.dart';
import 'card_reader.dart';
import 'card_snapshot.dart';
import 'company_guess.dart';
import 'logo_finder.dart';

/// 앞면 한 장으로 뒷면을 지어 준다.
///
/// 문자로 받은 명함처럼 **앞면만 있는 경우**를 위한 것이다. 앞면에는 대개 회사 로고와
/// 상호가 같이 찍혀 있으니, 그 둘을 뽑아 뒷면을 만들면 실물에 가까운 카드가 된다.
///
/// 읽어 낸 회사명은 [BackDesign]에만 들어간다. **명함 모델에 텍스트를 되돌리는 통로가
/// 아니다.** 이름·연락처는 여전히 저장하지 않고, 회사명도 뒷면을 그리는 데만 쓴다.
class BackDesigner {
  BackDesigner._();

  /// 앞면이 없으면 null. 회사명도 로고도 못 건지면 그때도 null이다.
  static Future<BackDesign?> fromFront(BusinessCard card) async {
    if (!card.hasFront) return null;
    return fromPhoto(card.frontImagePath!, card.frontCrop);
  }

  /// 아직 저장 전인 사진으로도 지을 수 있게 경로를 직접 받는다.
  static Future<BackDesign?> fromPhoto(String imagePath, CardCrop? crop) async {
    // 로고를 찾으려면 배경과 기울기가 빠진 그림이어야 한다. 글자 읽기와 같은 그림을 쓴다.
    final snapshot = await CardSnapshot.render(imagePath, crop);
    if (snapshot == null) return null;

    try {
      final text = await CardReader.readSnapshot(snapshot);
      final company = guessCompany(text.lines);
      // 글자 자리를 넘겨야 상호 글자를 로고로 착각하지 않는다.
      final logo = await LogoFinder.find(snapshot, text.boxes);

      return compose(company: company, logo: logo);
    } finally {
      await CardSnapshot.dispose(snapshot);
    }
  }

  /// 뽑아 온 회사명과 로고를 뒷면 설계도로 엮는다. 순수 함수라 따로 테스트한다.
  static BackDesign? compose({
    required CompanyGuess company,
    required LogoFind logo,
  }) {
    final name = company.name?.trim() ?? '';
    final hasName = name.isNotEmpty;

    if (!hasName && !logo.found) return null;

    final BackLayout layout;
    if (hasName && logo.found) {
      layout = BackLayout.centered;
    } else if (logo.found) {
      layout = BackLayout.logoOnly;
    } else {
      layout = BackLayout.nameOnly;
    }

    return BackDesign(
      company: name,
      tagline: hasName ? company.tagline : null,
      logo: logo.logo,
      // 앞면에서 로고를 배경째 떠다 얹으므로 바탕색이 앞면과 같아야 자연스럽다.
      background: logo.background,
      layout: layout,
    );
  }
}
