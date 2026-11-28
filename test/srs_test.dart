import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as f;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:hive_again/english_words.dart';
import 'package:hive_again/main.dart' as app;

late Directory _hiveDirectory;

Future<void> _openTestBoxes() async {
  app.meaningBox = await Hive.openBox('meaningBox');
  app.passiveCardsBox = await Hive.openBox('passiveCardsBox');
  app.activeCardsBox = await Hive.openBox('activeCardsBox');
  app.passiveDueBox = await Hive.openBox('passiveDueBox');
  app.activeDueBox = await Hive.openBox('activeDueBox');
  app.passiveStateBox = await Hive.openBox('passiveStateBox');
  app.activeStateBox = await Hive.openBox('activeStateBox');
  app.passiveArchiveBox = await Hive.openBox('passiveArchiveBox');
  app.activeArchiveBox = await Hive.openBox('activeArchiveBox');
}

Map<String, dynamic> _cardDue(DateTime due) => {
      ...f.Card().toJson(),
      'due': due.toIso8601String(),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    _hiveDirectory = await Directory.systemTemp.createTemp('angolmag_srs_');
    Hive.init(_hiveDirectory.path);
    await _openTestBoxes();
  });

  tearDown(() async {
    await Hive.close();
    await _hiveDirectory.delete(recursive: true);
  });

  test(
      'selects the earliest card in the current deck, independent of the old word',
      () async {
    final overdue = englishWords[0];
    final later = englishWords[1];
    app.meaningBox.put(overdue, 'első');
    app.meaningBox.put(later, 'második');
    await app.passiveCardsBox.put(overdue, _cardDue(DateTime.utc(2020, 1, 1)));
    await app.passiveCardsBox.put(later, _cardDue(DateTime.utc(2035, 1, 1)));
    app.currentWord.value = 'word-only-in-the-other-deck';

    await app.nextPassiveCard();

    expect(app.currentWord.value, overdue);
    expect(app.front.value, overdue);
    expect(app.back.value, 'első');
  });

  test(
      'review saves this card state and restores it from Hive on the next review',
      () async {
    final word = englishWords[0];
    app.currentWord.value = word;
    await app.passiveCardsBox.put(word, f.Card().toJson());

    await app.reviewPassive('good', speak: () async {});
    final afterGood =
        Map<String, dynamic>.from(app.passiveCardsBox.get(word) as Map);
    expect(afterGood, isNot(f.Card().toJson()));

    await Hive.close();
    await _openTestBoxes();
    app.currentWord.value = word;
    await app.reviewPassive('again', speak: () async {});

    final afterAgain =
        Map<String, dynamic>.from(app.passiveCardsBox.get(word) as Map);
    expect(afterAgain, isNot(equals(afterGood)));
    expect(app.passiveDueBox.get(word), afterAgain['due']);
    expect(app.passiveStateBox.get(word), afterAgain['state'].toString());
  });

  test(
      'adding five cards skips existing words without overwriting their progress',
      () async {
    final existingWord = englishWords[4];
    final existingCard = _cardDue(DateTime.utc(2040, 1, 1));
    await app.passiveCardsBox.put(existingWord, existingCard);

    await app.plusFivePassive();

    expect(app.passiveCardsBox.length, 6);
    expect(app.passiveCardsBox.get(existingWord), existingCard);
    expect(app.passiveCardsBox.keys.toSet().length, 6);
    expect(app.passiveDueBox.get(existingWord), existingCard['due']);
  });

  test('active and passive decks keep separate scheduling data', () async {
    final word = englishWords[0];
    final passiveInitial = f.Card().toJson();
    final activeInitial = f.Card().toJson();
    await app.passiveCardsBox.put(word, passiveInitial);
    await app.activeCardsBox.put(word, activeInitial);
    app.currentWord.value = word;

    await app.reviewActive('easy', speak: () async {});

    expect(app.passiveCardsBox.get(word), passiveInitial);
    expect(app.activeCardsBox.get(word), isNot(equals(activeInitial)));
    expect(app.activeDueBox.get(word), app.activeCardsBox.get(word)['due']);
  });

  test('due counts classify a card due now as due, not later', () async {
    final word = englishWords[0];
    await app.passiveCardsBox.put(word, _cardDue(DateTime.now()));

    await app.getPassiveDueAndLater();

    expect(app.dueCountPassive.value, 1);
    expect(app.laterCountPassive.value, 0);
  });

  test(
      'removing cards takes due cards first and can restore their saved history',
      () async {
    final dueWord = englishWords[0];
    final laterWord = englishWords[1];
    final dueCard = _cardDue(DateTime.utc(2020, 1, 1));
    final laterCard = _cardDue(DateTime.utc(2035, 1, 1));
    await app.passiveCardsBox.put(dueWord, dueCard);
    await app.passiveCardsBox.put(laterWord, laterCard);

    final removed = await app.removePassiveCards(1);

    expect(removed, [dueWord]);
    expect(app.passiveCardsBox.containsKey(dueWord), isFalse);
    expect(app.passiveCardsBox.get(laterWord), laterCard);
    expect(app.passiveArchiveBox.get(dueWord), dueCard);

    await app.restorePassiveCards(removed);

    expect(app.passiveCardsBox.get(dueWord), dueCard);
    expect(app.passiveArchiveBox.containsKey(dueWord), isFalse);
    expect(app.passiveDueBox.get(dueWord), dueCard['due']);
  });
}
