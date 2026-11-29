// import 'package:icons_launcher/cli_commands.dart';
// import 'package:icons_launcher/utils/cli_logger.dart';
// import 'package:icons_launcher/utils/constants.dart';
// import 'package:icons_launcher/utils/flavor_helper.dart';
// import 'package:icons_launcher/utils/icon.dart';
// import 'package:icons_launcher/utils/template.dart';
// import 'package:icons_launcher/utils/utils.dart';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:hive_again/english_words.dart';
import 'package:fsrs/fsrs.dart' as f;
import 'package:flutter_reactive_value/flutter_reactive_value.dart'; // state nem mentett
// import 'package:translator/translator.dart';
import 'package:hive_again/enhuDictionary.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart'; // válasz ikonok
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_persistent_value_notifier/flutter_persistent_value_notifier.dart'; // state mentett
import 'package:hive_again/animation_thingy.dart';
import 'package:url_launcher/url_launcher.dart'; // url-ek megnyitásához .. tádáá
import 'package:flutter_tts/flutter_tts.dart';

// Téma: 'system' | 'light' | 'dark' (SharedPreferences-be mentve)
final themeModeSetting = PersistentValueNotifier<String>(
  sharedPreferencesKey: 'themeMode',
  initialValue: 'system',
);

ThemeMode themeModeFromSetting(String v) {
  switch (v) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

final showBudges = PersistentValueNotifier<bool>(
  sharedPreferencesKey: 'showBudges',
  initialValue: false,
);

// var targetLanguage = "en";
// var sourceLanguage = "hu";

var currentWord = ReactiveValueNotifier("");
var currentMeaning = ReactiveValueNotifier("");

var front = ReactiveValueNotifier("");
var back = ReactiveValueNotifier("");

var mode; // active or passive

var meaningBox;
var passiveCardsBox;
var activeCardsBox;
var passiveDueBox;
var activeDueBox;
var passiveStateBox;
var activeStateBox;
var passiveArchiveBox;
var activeArchiveBox;

var newStateCountPassive = ReactiveValueNotifier(0);
var learningCountPassive = ReactiveValueNotifier(0);
var reviewCountPassive = ReactiveValueNotifier(0);
var relearningCountPassive = ReactiveValueNotifier(0);

var newStateCountActive = ReactiveValueNotifier(0);
var learningCountActive = ReactiveValueNotifier(0);
var reviewCountActive = ReactiveValueNotifier(0);
var relearningCountActive = ReactiveValueNotifier(0);

var dueCountPassive = ReactiveValueNotifier(0);
var laterCountPassive = ReactiveValueNotifier(0);
var dueCountActive = ReactiveValueNotifier(0);
var laterCountActive = ReactiveValueNotifier(0);

var currentDue = ReactiveValueNotifier(0);

final fsrs = f.FSRS();

var flutterTts = FlutterTts();
final appIsInitialized = ValueNotifier<bool>(false);
final appStartupError = ValueNotifier<String?>(null);

// final translator = GoogleTranslator();

void main() async {
  WidgetsFlutterBinding
      .ensureInitialized(); // ez nem tudom mit csinál de nyafogott nélküle

  await initPersistentValueNotifier(
      prefix:
          'io.github.nameweird.angolmag'); // A unique SharedPreferences prefix for your app

  // Draw Flutter's own splash immediately. Loading the local dictionary and
  // opening Hive boxes can take long enough to look like the app has frozen.
  runApp(ValueListenableBuilder<String>(
    valueListenable: themeModeSetting,
    builder: (context, mode, _) => MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFFFF8E8),
          foregroundColor: Color(0xFF26352E),
          elevation: 0,
          centerTitle: true,
        ),
        scaffoldBackgroundColor: const Color(0xFFFFF8E8),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF54745B),
          surface: const Color(0xFFFFFDF7),
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFFFFFDF7),
          elevation: 1,
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: Color(0xFFEAE5D8)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF355640),
            side: const BorderSide(color: Color(0xFFB8C9B5)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFA7C99D),
          brightness: Brightness.dark,
        ),
      ),
      themeMode: themeModeFromSetting(mode),
      debugShowCheckedModeBanner: false,
      title: 'AngolMag',
      home: ValueListenableBuilder<bool>(
        valueListenable: appIsInitialized,
        builder: (context, initialized, _) => initialized
            ? const HomeRoute()
            : ValueListenableBuilder<String?>(
                valueListenable: appStartupError,
                builder: (context, error, _) => StartupSplash(error: error),
              ),
      ),
    ),
  ));

// var engines = await glFlutterTts.getEngines;

  // Web: a böngészőben nincs Android TTS motor, ezért ott kihagyjuk.
  try {
    if (!kIsWeb) await flutterTts.setEngine("com.google.android.tts");
    await flutterTts.setLanguage("en-US");
    await flutterTts.awaitSpeakCompletion(true);
  } catch (e) {
    // TTS nem elérhető ezen a platformon
  }

  try {
    await Hive.initFlutter();

    meaningBox = await Hive.openBox('meaningBox');
    passiveCardsBox = await Hive.openBox('passiveCardsBox');
    activeCardsBox = await Hive.openBox('activeCardsBox');
    passiveDueBox = await Hive.openBox('passiveDueBox');
    activeDueBox = await Hive.openBox('activeDueBox');
    passiveStateBox = await Hive.openBox('passiveStateBox');
    activeStateBox = await Hive.openBox('activeStateBox');
    passiveArchiveBox = await Hive.openBox('passiveArchiveBox');
    activeArchiveBox = await Hive.openBox('activeArchiveBox');

    await _syncDeckMetadata(passiveCardsBox, passiveDueBox, passiveStateBox);
    await _syncDeckMetadata(activeCardsBox, activeDueBox, activeStateBox);

    // A szótár csak első indításkor kerül a helyi adatbázisba. A korábbi
    // clear + putAll minden megnyitáskor újraírta az egész szótárat, és ez
    // hosszú ideig a splash képernyőn tarthatta az alkalmazást.
    if (meaningBox.isEmpty) {
      await meaningBox.putAll(enhuDictionary);
    }

    // print(await meaningBox.length);

    // await passiveCardsBox.clear();
    // await passiveDueBox.clear();
    // await activeCardsBox.clear();
    // await activeDueBox.clear();
    // await passiveStateBox.clear();
    // await activeStateBox.clear();

    // print("passiveCardsBox.length: ${passiveCardsBox.length}");

    // // adunk +5öt a passzívhoz
    // await plusFivePassive();

    // // kövi kari
    // await nextPassiveCard();

    // // reviewolunk egyet
    // await reviewPassive("again");

    // // stats betöltése
    await getStatsAll();
    // print(dueCountPassive.value);
    // print(laterCountPassive.value);
    // await plusFivePassive();
    // await nextPassiveCard();
    // print("${currentWord.value} ${currentMeaning.value}");

    appIsInitialized.value = true;
  } catch (e, stackTrace) {
    debugPrint('App startup failed: $e\n$stackTrace');
    appStartupError.value =
        'Nem sikerült betölteni az alkalmazás adatait. Indítsd újra az appot.';
  }
}

class StartupSplash extends StatelessWidget {
  const StartupSplash({super.key, this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child:
                      Image.asset('assets/app_icon.png', width: 84, height: 84),
                ),
                const SizedBox(width: 18),
                Text(
                  'AngolMag',
                  style: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            if (error != null) ...[
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class HomeRoute extends StatelessWidget {
  const HomeRoute({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          // Görgethető, de legalább a viewport magasságú tartalom, hogy a
          // kártyák függőlegesen középre kerüljenek (ListView-ban a Spacer /
          // Expanded nem működik, mert a magasság nincs korlátozva).
          const vPad = EdgeInsets.only(top: 12, bottom: 24);
          return SingleChildScrollView(
            padding: vPad,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - vPad.vertical)
                      .clamp(0.0, double.infinity)),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    // Felső sor: a görgethető tartalom része (nem rögzített).
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                            maxWidth: wide
                                ? kContentMaxWidth + 2 * kTopRowOverhang
                                : double.infinity),
                        child: Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: wide ? 0 : 10),
                          child: const TopRow(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                              maxWidth:
                                  wide ? kContentMaxWidth : double.infinity),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Card(
                                margin: const EdgeInsets.all(10),
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Column(
                                    children: [
                                      const _HomeSectionTitle(
                                        title: 'Passzív szókincs',
                                        subtitle: 'Felismerés és megértés',
                                      ),
                                      Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 8,
                                            runSpacing: 2,
                                            children: [
                                              _HomeStat(
                                                  label: 'Új',
                                                  value: newStateCountPassive
                                                      .reactiveValue(context)),
                                              _HomeStat(
                                                  label: 'Tanulás',
                                                  value: learningCountPassive
                                                      .reactiveValue(context)),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 8,
                                            runSpacing: 2,
                                            children: [
                                              _HomeStat(
                                                  label: 'Átnéznivaló',
                                                  value: reviewCountPassive
                                                      .reactiveValue(context)),
                                              _HomeStat(
                                                  label: 'Újratanulás',
                                                  value: relearningCountPassive
                                                      .reactiveValue(context)),
                                            ],
                                          ),
                                          const Divider(),
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 8,
                                            runSpacing: 2,
                                            children: [
                                              _HomeStat(
                                                  label: 'Esedékes',
                                                  value: dueCountPassive
                                                      .reactiveValue(context),
                                                  prominent: true),
                                              _HomeStat(
                                                  label: 'Később',
                                                  value: laterCountPassive
                                                      .reactiveValue(context)),
                                            ],
                                          ),
                                        ],
                                      ),
                                      Wrap(
                                        alignment: WrapAlignment.spaceEvenly,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          OutlinedButton(
                                            child: const FaIcon(
                                                FontAwesomeIcons.dumbbell),
                                            onPressed: () async {
                                              mode = "passive";
                                              if (dueCountPassive.value == 0) {
                                                showDialog(
                                                    context: context,
                                                    builder:
                                                        (BuildContext context) {
                                                      return const AlertDialog(
                                                        title: Text("Ó jaj!"),
                                                        content: Text(
                                                            "Nincs esedékes átnéznivaló..."),
                                                      );
                                                    });
                                              } else {
                                                await nextPassiveCard();
                                                await getStatsAll();
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (context) =>
                                                          const ReviewRoute()),
                                                );
                                              }
                                            },
                                          ),
                                          OutlinedButton(
                                            onPressed: () async {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (context) =>
                                                        const ReviewRoute()),
                                              );
                                              front.value = "";
                                              back.value = "";
                                              mode = "passive";
                                              await plusFivePassive();
                                              await nextPassiveCard();
                                              await getStatsAll();
                                            },
                                            child: const Text('+5'),
                                          ),
                                          OutlinedButton(
                                            onPressed: () async {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (context) =>
                                                        const ReviewRoute()),
                                              );
                                              front.value = "";
                                              back.value = "";
                                              mode = "passive";
                                              await plusFivePassive();
                                              await plusFivePassive();
                                              await nextPassiveCard();
                                              await getStatsAll();
                                            },
                                            child: const Text('+10'),
                                          ),
                                          OutlinedButton(
                                            onPressed: () async {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (context) =>
                                                        const ReviewRoute()),
                                              );
                                              front.value = "";
                                              back.value = "";
                                              mode = "passive";
                                              await plusFivePassive();
                                              await plusFivePassive();
                                              await plusFivePassive();
                                              await plusFivePassive();
                                              await nextPassiveCard();
                                              await getStatsAll();
                                            },
                                            child: const Text('+20'),
                                          ),
                                          OutlinedButton(
                                            onPressed: () =>
                                                _showRemoveCardsDialog(
                                              context,
                                              cardsBox: passiveCardsBox,
                                              dueBox: passiveDueBox,
                                              stateBox: passiveStateBox,
                                              archiveBox: passiveArchiveBox,
                                            ),
                                            child: const Text('−5'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Card(
                                margin: const EdgeInsets.all(10),
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Column(
                                    children: [
                                      const _HomeSectionTitle(
                                        title: 'Aktív szókincs',
                                        subtitle: 'Felidézés és használat',
                                      ),
                                      // Text(
                                      //     '${statsPassiveState.value.due} ${statsPassiveState.value.later} ${statsPassiveState.value.learning} ${statsPassiveState.value.overdue}'),
                                      // Text(statsActiveState.value.toString()), // nem kell
                                      Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 8,
                                            runSpacing: 2,
                                            children: [
                                              _HomeStat(
                                                  label: 'Új',
                                                  value: newStateCountActive
                                                      .reactiveValue(context)),
                                              _HomeStat(
                                                  label: 'Tanulás',
                                                  value: learningCountActive
                                                      .reactiveValue(context)),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 8,
                                            runSpacing: 2,
                                            children: [
                                              _HomeStat(
                                                  label: 'Átnéznivaló',
                                                  value: reviewCountActive
                                                      .reactiveValue(context)),
                                              _HomeStat(
                                                  label: 'Újratanulás',
                                                  value: relearningCountActive
                                                      .reactiveValue(context)),
                                            ],
                                          ),
                                          const Divider(),
                                          Wrap(
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 8,
                                            runSpacing: 2,
                                            children: [
                                              _HomeStat(
                                                  label: 'Esedékes',
                                                  value: dueCountActive
                                                      .reactiveValue(context),
                                                  prominent: true),
                                              _HomeStat(
                                                  label: 'Később',
                                                  value: laterCountActive
                                                      .reactiveValue(context)),
                                            ],
                                          ),
                                        ],
                                      ),
                                      Wrap(
                                        alignment: WrapAlignment.spaceEvenly,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          OutlinedButton(
                                            child: const FaIcon(
                                                FontAwesomeIcons.dumbbell),
                                            onPressed: () async {
                                              await getStatsAll();
                                              if (dueCountActive.value == 0) {
                                                showDialog(
                                                    context: context,
                                                    builder:
                                                        (BuildContext context) {
                                                      return const AlertDialog(
                                                        title: Text("Ó jaj!"),
                                                        content: Text(
                                                            "Nincs esedékes átnéznivaló..."),
                                                      );
                                                    });
                                              } else {
                                                mode = "active";
                                                await nextActiveCard();
                                                await getStatsAll();
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                      builder: (context) =>
                                                          const ReviewRoute()),
                                                );
                                              }
                                            },
                                          ),
                                          OutlinedButton(
                                            onPressed: () async {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (context) =>
                                                        const ReviewRoute()),
                                              );
                                              front.value = "";
                                              back.value = "";
                                              mode = "active";
                                              await plusFiveActive();
                                              await nextActiveCard();
                                              await getStatsAll();
                                            },
                                            child: const Text('+5'),
                                          ),
                                          OutlinedButton(
                                            onPressed: () async {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (context) =>
                                                        const ReviewRoute()),
                                              );
                                              front.value = "";
                                              back.value = "";
                                              mode = "active";
                                              await plusFiveActive();
                                              await plusFiveActive();
                                              await nextActiveCard();
                                              await getStatsAll();
                                            },
                                            child: const Text('+10'),
                                          ),
                                          OutlinedButton(
                                            onPressed: () async {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (context) =>
                                                        const ReviewRoute()),
                                              );
                                              front.value = "";
                                              back.value = "";
                                              mode = "active";
                                              await plusFiveActive();
                                              await plusFiveActive();
                                              await plusFiveActive();
                                              await plusFiveActive();
                                              await nextActiveCard();
                                              await getStatsAll();
                                            },
                                            child: const Text('+20'),
                                          ),
                                          OutlinedButton(
                                            onPressed: () =>
                                                _showRemoveCardsDialog(
                                              context,
                                              cardsBox: activeCardsBox,
                                              dueBox: activeDueBox,
                                              stateBox: activeStateBox,
                                              archiveBox: activeArchiveBox,
                                            ),
                                            child: const Text('−5'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // stats frissítés...
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: IconButton(
                                        onPressed: () async {
                                          await getStatsAll();
                                          const snackBar = SnackBar(
                                            content:
                                                Text('Statisztikák frissítve'),
                                          );
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(snackBar);
                                        },
                                        icon: const FaIcon(
                                            FontAwesomeIcons.arrowsRotate)),
                                  )
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// A fő tartalom maximális szélessége széles képernyőn.
const double kContentMaxWidth = 560;
// Ennyivel lóg túl a felső sor a tartalom szélén (>= 720 px).
const double kTopRowOverhang = 24;

class _HomeSectionTitle extends StatelessWidget {
  const _HomeSectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        children: [
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: colors.onSurface)),
          const SizedBox(height: 4),
          Text(subtitle.toUpperCase(),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _HomeStat extends StatelessWidget {
  const _HomeStat(
      {required this.label, required this.value, this.prominent = false});

  final String label;
  final Object value;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: prominent
            ? colors.primaryContainer
            : colors.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text.rich(TextSpan(children: [
        TextSpan(
            text: '$value  ',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                color:
                    prominent ? colors.onPrimaryContainer : colors.onSurface)),
        TextSpan(
            text: label,
            style: TextStyle(
                fontSize: 12,
                color: prominent
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant)),
      ])),
    );
  }
}

/// Felső sor: balra az "AngolMag" szóvédjegy, jobbra a téma váltó
/// (DRK/LGT). Az appnak nincs felület-nyelv váltója, ezért ENG/HUN nincs.
class TopRow extends StatelessWidget {
  const TopRow({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.asset('assets/app_icon.png', width: 36, height: 36),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'AngolMag',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        TopRowButton(
          label: isDark ? 'LGT' : 'DRK',
          tooltip: isDark ? 'Világos mód' : 'Sötét mód',
          onPressed: () {
            themeModeSetting.value = isDark ? 'light' : 'dark';
          },
        ),
      ],
    );
  }
}

/// 13px, min. 52x38, 1.5px keret, szögletes sarkok, borostyán színek.
class TopRowButton extends StatelessWidget {
  const TopRowButton(
      {super.key, required this.label, required this.onPressed, this.tooltip});

  final String label;
  final String? tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = isDark ? Colors.amber : theme.colorScheme.primary;
    final button = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(52, 38),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(color: color, width: 1.5),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        textStyle: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.5),
      ),
      child: Text(label),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class ReviewRoute extends StatelessWidget {
  const ReviewRoute({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        toolbarHeight: 72,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${(currentDue.reactiveValue(context) - 1).clamp(0, 9999)}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              'hátralévő kártya',
              style:
                  TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Column(
            children: [
              Expanded(
                child: Card(
                  margin: EdgeInsets.zero,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxHeight < 500;
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Column(
                              children: [
                                Text('KÉRDÉS', style: _reviewEyebrow(context)),
                                const SizedBox(height: 12),
                                Text(
                                  front.reactiveValue(context),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: compact ? 25 : 32,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Divider(color: colorScheme.outlineVariant),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Column(
                              children: [
                                Text('VÁLASZ', style: _reviewEyebrow(context)),
                                const SizedBox(height: 12),
                                AnimationThingy(
                                  text: back.reactiveValue(context),
                                  fontSize: compact ? 25 : 30,
                                  color: colorScheme.primary,
                                ),
                              ],
                            ),
                          ),
                          Column(
                            children: [
                              Text(
                                'Mennyire tudtad?',
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    _ReviewRating(
                                      label: 'Újra',
                                      icon: FontAwesomeIcons.faceSadCry,
                                      color: const Color(0xFF46627C),
                                      onPressed: () =>
                                          _submitReview(context, 'again'),
                                    ),
                                    _ReviewRating(
                                      label: 'Nehéz',
                                      icon: FontAwesomeIcons.faceRollingEyes,
                                      color: const Color(0xFF527452),
                                      onPressed: () =>
                                          _submitReview(context, 'hard'),
                                    ),
                                    _ReviewRating(
                                      label: 'Jó',
                                      icon: FontAwesomeIcons.faceSmileBeam,
                                      color: const Color(0xFF946A27),
                                      onPressed: () =>
                                          _submitReview(context, 'good'),
                                    ),
                                    _ReviewRating(
                                      label: 'Könnyű',
                                      icon: FontAwesomeIcons.faceKissWinkHeart,
                                      color: const Color(0xFF9A514A),
                                      onPressed: () =>
                                          _submitReview(context, 'easy'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ReviewTool(
                    label: 'Wiktionary',
                    icon: FontAwesomeIcons.w,
                    onPressed: () => _openReviewUrl(
                      'https://hu.wiktionary.org/wiki/${currentWord.value}',
                    ),
                  ),
                  _ReviewTool(
                    label: 'Hunglish',
                    icon: FontAwesomeIcons.h,
                    onPressed: () => _openReviewUrl(
                      'https://hunglish.hu/search?huSentence=&enSentence=${currentWord.value}&doc.genre=-10',
                    ),
                  ),
                  _ReviewTool(
                    label: 'Fordítás',
                    icon: FontAwesomeIcons.g,
                    onPressed: () => _openReviewUrl(
                      'https://translate.google.com/?sl=en&tl=hu&text=${currentWord.value}&op=translate',
                    ),
                  ),
                  _ReviewTool(
                    label: 'Kiejtés',
                    icon: FontAwesomeIcons.volumeHigh,
                    onPressed: () => FlutterTts().speak(currentWord.value),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

TextStyle _reviewEyebrow(BuildContext context) => TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
    );

Future<void> _submitReview(BuildContext context, String rating) async {
  if (_isSubmittingReview || currentWord.value.isEmpty) return;
  _isSubmittingReview = true;
  try {
    if (mode == 'passive') {
      await reviewPassive(rating);
    } else if (mode == 'active') {
      await reviewActive(rating);
    }
    if (mode != 'passive' && mode != 'active') return;
    await getStatsAll();
    if (!context.mounted) return;
    final dueCount =
        mode == 'passive' ? dueCountPassive.value : dueCountActive.value;
    if (dueCount == 0) {
      Navigator.pop(context);
    } else if (mode == 'passive') {
      await nextPassiveCard();
    } else if (mode == 'active') {
      await nextActiveCard();
    }
  } finally {
    _isSubmittingReview = false;
  }
}

bool _isSubmittingReview = false;

Future<void> _openReviewUrl(String url) async {
  await launchUrl(Uri.parse(url));
}

class _ReviewRating extends StatelessWidget {
  const _ReviewRating({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final FaIconData icon;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: Center(child: FaIcon(icon, size: 27, color: color)),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewTool extends StatelessWidget {
  const _ReviewTool({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final FaIconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Expanded(
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(vertical: 5),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: color.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(child: FaIcon(icon, size: 16, color: color)),
              ),
            ),
            const SizedBox(height: 3),
            Text(label, maxLines: 1, style: const TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

Future<void> _syncDeckMetadata(
    dynamic cardsBox, dynamic dueBox, dynamic stateBox) async {
  for (final key in cardsBox.keys) {
    final data = _storedCard(cardsBox, key);
    if (data != null) await _saveCardMetadata(key, data, dueBox, stateBox);
  }
}

String? _cardState(Map<String, dynamic>? data) {
  final value = data?['state'];
  return value?.toString().split('.').last;
}

Future<void> getPassiveStats() async {
  newStateCountPassive.value = 0;
  learningCountPassive.value = 0;
  reviewCountPassive.value = 0;
  relearningCountPassive.value = 0;
  for (final key in passiveCardsBox.keys) {
    final state = _cardState(_storedCard(passiveCardsBox, key));
    if (state == "newState") {
      newStateCountPassive.value = newStateCountPassive.value + 1;
    } else if (state == "learning") {
      learningCountPassive.value = learningCountPassive.value + 1;
    } else if (state == "review") {
      reviewCountPassive.value = reviewCountPassive.value + 1;
    } else if (state == "relearning") {
      relearningCountPassive.value = relearningCountPassive.value + 1;
    }
  }
}

Future<void> plusFivePassive() => _addFiveNewCards(
    passiveCardsBox, passiveDueBox, passiveStateBox, passiveArchiveBox);

Future<void> nextPassiveCard() => _selectNextCard(
      passiveCardsBox,
      frontForWord: (word) => word,
      backForWord: (word) => meaningBox.get(word, defaultValue: ''),
    );

Future<void> reviewPassive(String rating, {Future<void> Function()? speak}) =>
    _reviewCurrentCard(
      passiveCardsBox,
      passiveDueBox,
      passiveStateBox,
      rating,
      speak ?? ttsBothPassive,
    );

Future<List<String>> removePassiveCards(int count) => _removeCardsFromDeck(
      cardsBox: passiveCardsBox,
      dueBox: passiveDueBox,
      stateBox: passiveStateBox,
      archiveBox: passiveArchiveBox,
      count: count,
    );

Future<void> restorePassiveCards(List<String> words) => _restoreArchivedCards(
      words: words,
      cardsBox: passiveCardsBox,
      dueBox: passiveDueBox,
      stateBox: passiveStateBox,
      archiveBox: passiveArchiveBox,
    );

Future<void> getActiveStats() async {
  newStateCountActive.value = 0;
  learningCountActive.value = 0;
  reviewCountActive.value = 0;
  relearningCountActive.value = 0;
  for (final key in activeCardsBox.keys) {
    final state = _cardState(_storedCard(activeCardsBox, key));
    if (state == "newState") {
      newStateCountActive.value = newStateCountActive.value + 1;
    } else if (state == "learning") {
      learningCountActive.value = learningCountActive.value + 1;
    } else if (state == "review") {
      reviewCountActive.value = reviewCountActive.value + 1;
    } else if (state == "relearning") {
      relearningCountActive.value = relearningCountActive.value + 1;
    }
  }
  // print("newState: ${newStateCountActive.value}");
  // print("learning: ${learningCountActive.value}");
  // print("review: ${reviewCountActive.value}");
  // print("relearning: ${relearningCountActive.value}");
}

Future<void> plusFiveActive() => _addFiveNewCards(
    activeCardsBox, activeDueBox, activeStateBox, activeArchiveBox);

Future<void> nextActiveCard() => _selectNextCard(
      activeCardsBox,
      frontForWord: (word) => meaningBox.get(word, defaultValue: ''),
      backForWord: (word) => word,
    );

Future<void> reviewActive(String rating, {Future<void> Function()? speak}) =>
    _reviewCurrentCard(
      activeCardsBox,
      activeDueBox,
      activeStateBox,
      rating,
      speak ?? ttsBothActive,
    );

Future<List<String>> removeActiveCards(int count) => _removeCardsFromDeck(
      cardsBox: activeCardsBox,
      dueBox: activeDueBox,
      stateBox: activeStateBox,
      archiveBox: activeArchiveBox,
      count: count,
    );

Future<void> restoreActiveCards(List<String> words) => _restoreArchivedCards(
      words: words,
      cardsBox: activeCardsBox,
      dueBox: activeDueBox,
      stateBox: activeStateBox,
      archiveBox: activeArchiveBox,
    );

Future<void> _addFiveNewCards(dynamic cardsBox, dynamic dueBox,
    dynamic stateBox, dynamic archiveBox) async {
  await _syncDeckMetadata(cardsBox, dueBox, stateBox);
  var added = 0;
  for (final word in englishWords) {
    if (cardsBox.containsKey(word)) continue;
    final data = _storedCard(archiveBox, word) ?? f.Card().toJson();
    await archiveBox.delete(word);
    await cardsBox.put(word, data);
    await _saveCardMetadata(word, data, dueBox, stateBox);
    added++;
    if (added == 5) break;
  }
}

Future<List<String>> _removeCardsFromDeck({
  required dynamic cardsBox,
  required dynamic dueBox,
  required dynamic stateBox,
  required dynamic archiveBox,
  required int count,
}) async {
  final candidates = <({String word, DateTime due})>[];
  for (final key in cardsBox.keys) {
    final data = _storedCard(cardsBox, key);
    final due = data == null ? null : _storedDue(data);
    if (due != null) candidates.add((word: key.toString(), due: due));
  }
  candidates.sort((a, b) => a.due.compareTo(b.due));

  final removed = <String>[];
  for (final candidate in candidates.take(count)) {
    final data = _storedCard(cardsBox, candidate.word);
    if (data == null) continue;
    await archiveBox.put(candidate.word, data);
    await cardsBox.delete(candidate.word);
    await dueBox.delete(candidate.word);
    await stateBox.delete(candidate.word);
    removed.add(candidate.word);
  }
  return removed;
}

Future<void> _restoreArchivedCards({
  required List<String> words,
  required dynamic cardsBox,
  required dynamic dueBox,
  required dynamic stateBox,
  required dynamic archiveBox,
}) async {
  for (final word in words) {
    final data = _storedCard(archiveBox, word);
    if (data == null) continue;
    await cardsBox.put(word, data);
    await _saveCardMetadata(word, data, dueBox, stateBox);
    await archiveBox.delete(word);
  }
}

Future<void> _showRemoveCardsDialog(
  BuildContext context, {
  required dynamic cardsBox,
  required dynamic dueBox,
  required dynamic stateBox,
  required dynamic archiveBox,
}) async {
  await getStatsAll();
  if (!context.mounted) return;
  final isPassive = identical(cardsBox, passiveCardsBox);
  final due = isPassive ? dueCountPassive.value : dueCountActive.value;
  final later = isPassive ? laterCountPassive.value : laterCountActive.value;
  final total = due + later;
  final controller = TextEditingController(text: '5');
  final count = await showDialog<int>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Kártyák kivétele'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Esedékes: $due · Később: $later'),
          const SizedBox(height: 12),
          const Text('A leghamarabb esedékes kártyákat veszi ki először.'),
          TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Kiveendő kártyák száma',
              suffixText: 'db',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Mégse'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            dialogContext,
            int.tryParse(controller.text),
          ),
          child: const Text('Kivétel'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (!context.mounted) return;
  if (count == null || count <= 0) return;
  if (count > total) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Legfeljebb $total kártyát lehet kivenni.')),
    );
    return;
  }

  final removed = await _removeCardsFromDeck(
    cardsBox: cardsBox,
    dueBox: dueBox,
    stateBox: stateBox,
    archiveBox: archiveBox,
    count: count,
  );
  await getStatsAll();
  if (!context.mounted || removed.isEmpty) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('${removed.length} kártya kivéve'),
      action: SnackBarAction(
        label: 'Visszavonás',
        onPressed: () async {
          await _restoreArchivedCards(
            words: removed,
            cardsBox: cardsBox,
            dueBox: dueBox,
            stateBox: stateBox,
            archiveBox: archiveBox,
          );
          await getStatsAll();
        },
      ),
    ),
  );
}

Map<String, dynamic>? _storedCard(dynamic cardsBox, dynamic word) {
  final value = cardsBox.get(word);
  if (value is! Map) return null;
  return Map<String, dynamic>.from(value);
}

DateTime? _storedDue(Map<String, dynamic> data) {
  final value = data['due'];
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}

Future<void> _saveCardMetadata(dynamic word, Map<String, dynamic> data,
    dynamic dueBox, dynamic stateBox) async {
  // Keep the legacy boxes in sync for compatibility; card JSON is canonical.
  await dueBox.put(word, data['due']);
  await stateBox.put(word, data['state'].toString());
}

Future<void> _selectNextCard(
  dynamic cardsBox, {
  required String Function(String word) frontForWord,
  required String Function(String word) backForWord,
}) async {
  String? nextWord;
  DateTime? earliestDue;
  for (final key in cardsBox.keys) {
    final word = key.toString();
    final data = _storedCard(cardsBox, key);
    final due = data == null ? null : _storedDue(data);
    if (due == null) continue;
    if (earliestDue == null || due.isBefore(earliestDue)) {
      nextWord = word;
      earliestDue = due;
    }
  }

  if (nextWord == null) {
    currentWord.value = '';
    currentMeaning.value = '';
    front.value = '';
    back.value = '';
    return;
  }

  currentWord.value = nextWord;
  currentMeaning.value = meaningBox.get(nextWord, defaultValue: '');
  front.value = frontForWord(nextWord);
  back.value = backForWord(nextWord);
}

Future<void> _reviewCurrentCard(
  dynamic cardsBox,
  dynamic dueBox,
  dynamic stateBox,
  String rating,
  Future<void> Function() speak,
) async {
  final data = _storedCard(cardsBox, currentWord.value);
  if (data == null) return;

  final oldCard = f.Card.fromJson(data);
  final reviewedAt = DateTime.now();
  final choices = fsrs.repeat(oldCard, reviewedAt);
  final f.Rating fsrsRating;
  switch (rating) {
    case 'again':
      fsrsRating = f.Rating.again;
    case 'hard':
      fsrsRating = f.Rating.hard;
    case 'good':
      fsrsRating = f.Rating.good;
    case 'easy':
      fsrsRating = f.Rating.easy;
    default:
      return;
  }

  final updatedCard = choices[fsrsRating]!.card;
  final updatedData = updatedCard.toJson();
  await cardsBox.put(currentWord.value, updatedData);
  await _saveCardMetadata(currentWord.value, updatedData, dueBox, stateBox);
  await speak();
}

Future<void> getPassiveDueAndLater() async {
  dueCountPassive.value = 0;
  laterCountPassive.value = 0;
  final now = DateTime.now();
  for (final key in passiveCardsBox.keys) {
    final data = _storedCard(passiveCardsBox, key);
    final due = data == null ? null : _storedDue(data);
    if (due == null) continue;
    if (!due.isAfter(now)) {
      dueCountPassive.value = dueCountPassive.value + 1;
    } else {
      laterCountPassive.value = laterCountPassive.value + 1;
    }
  }
}

Future<void> getActiveDueAndLater() async {
  dueCountActive.value = 0;
  laterCountActive.value = 0;
  final now = DateTime.now();
  for (final key in activeCardsBox.keys) {
    final data = _storedCard(activeCardsBox, key);
    final due = data == null ? null : _storedDue(data);
    if (due == null) continue;
    if (!due.isAfter(now)) {
      dueCountActive.value = dueCountActive.value + 1;
    } else {
      laterCountActive.value = laterCountActive.value + 1;
    }
  }
}

Future<void> getStatsAll() async {
  await getPassiveStats();
  await getActiveStats();
  await getPassiveDueAndLater();
  await getActiveDueAndLater();
  if (mode == "passive") {
    currentDue.value = dueCountPassive.value;
  } else {
    currentDue.value = dueCountActive.value;
  }
}

Future<void> ttsBothPassive() async {
  await flutterTts.setLanguage("en-US");
  await FlutterTts().speak(currentWord.value);
  // await Future.delayed(Duration(milliseconds: 750));
  await flutterTts.setLanguage("hu-HU");
  await FlutterTts().speak(currentMeaning.value);
  await flutterTts.setLanguage("en-US");
  // await Future.delayed(Duration(milliseconds: 750));
}

Future<void> ttsBothActive() async {
  await flutterTts.setLanguage("hu-HU");
  await FlutterTts().speak(currentMeaning.value);
  await flutterTts.setLanguage("en-US");
  await FlutterTts().speak(currentWord.value);
  // await Future.delayed(Duration(milliseconds: 750));
}
