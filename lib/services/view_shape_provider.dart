import 'package:flutter/foundation.dart';
import 'package:quran_fi/consts/view_shapes.dart';
import 'package:quran_fi/services/shared_prefs.dart';

/// حالة شكل الشاشتين، محفوظة محليًا وتُطبَّق فورًا بدون إعادة تشغيل.
///
/// مفاتيح التخزين مسجّلة في FR-36: `surahListShape` و`playerShape`.
class ViewShapeProvider extends ChangeNotifier {
  SurahListShape _listShape = SurahListShape.current;
  PlayerShape _playerShape = PlayerShape.current;

  SurahListShape get listShape => _listShape;
  PlayerShape get playerShape => _playerShape;

  /// يقرأ الشكلين المحفوظين عند بدء التطبيق.
  Future<void> load() async {
    final list = await SharedPrefs.getSurahListShape();
    final player = await SharedPrefs.getPlayerShape();
    final newList = surahListShapeFromName(list);
    final newPlayer = playerShapeFromName(player);
    if (newList == _listShape && newPlayer == _playerShape) return;
    _listShape = newList;
    _playerShape = newPlayer;
    notifyListeners();
  }

  /// يغيّر شكل قائمة السور ويحفظه.
  Future<void> setListShape(SurahListShape shape) async {
    if (shape == _listShape) return;
    _listShape = shape;
    notifyListeners();
    await SharedPrefs.setSurahListShape(shape.name);
  }

  /// يغيّر شكل المشغّل ويحفظه.
  Future<void> setPlayerShape(PlayerShape shape) async {
    if (shape == _playerShape) return;
    _playerShape = shape;
    notifyListeners();
    await SharedPrefs.setPlayerShape(shape.name);
  }
}
