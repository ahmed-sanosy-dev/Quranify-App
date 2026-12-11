import 'package:flutter/material.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:sleek_circular_slider/sleek_circular_slider.dart';

class SleepTimerDialog extends StatefulWidget {
  const SleepTimerDialog({super.key});

  @override
  State<SleepTimerDialog> createState() => _SleepTimerDialogState();
}

class _SleepTimerDialogState extends State<SleepTimerDialog> {
  final List<int> times = [5, 10, 15, 30, 45, 60];

  /// R2-٥: كان المؤقّت بيبدأ على «٠» ويعرضها كخيار، وده مش مؤقّت. أقل قيمة
  /// معروضة بقت ٥ دقايق.
  int sleepTime = 5;

  void _setSleepTimer() {
    final pageManager = getIt<PageManager>();
    pageManager.setSleepTimer(sleepTime);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      actions: [
        // قرار أحمد: إلغاء صريح للمؤقّت (مش بس اختيار مدة جديدة).
        ValueListenableBuilder<int>(
          valueListenable: getIt<PageManager>().sleepTimer,
          builder: (context, remaining, _) => remaining <= 0
              ? const SizedBox.shrink()
              : TextButton(
                  onPressed: () {
                    getIt<PageManager>().cancelSleepTimer();
                    Navigator.of(context).pop();
                  },
                  child: const Text('إلغاء المؤقّت'),
                ),
        ),
        TextButton(
            onPressed: Navigator.of(context).pop,
            child: Text(AppLocalizations.of(context).cancel)),
        TextButton(
            onPressed: () {
              _setSleepTimer();
              Navigator.of(context).pop();
            },
            child: Text(AppLocalizations.of(context).ok))
      ],
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            AppLocalizations.of(context).sleepTimer,
            style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily, fontSize: 24),
          ),
          const SizedBox(
            height: 30,
          ),

          // circular slider
          SleekCircularSlider(
            appearance: CircularSliderAppearance(
                customWidths: CustomSliderWidths(progressBarWidth: 20),
                infoProperties: InfoProperties(
                  mainLabelStyle: TextStyle(
                      fontFamily: TarteelTokens.headingFontFamily,
                      fontSize: 50),
                  modifier: (percentage) =>
                      percentage.toInt().clamp(5, 60).toString(),
                ),
                angleRange: 360,
                size: 200,
                startAngle: 270,
                counterClockwise: false,
                customColors: CustomSliderColors(
                    dynamicGradient: false,
                    progressBarColor: Theme.of(context).colorScheme.onPrimary,
                    shadowColor: null,
                    shadowMaxOpacity: 0)),
            onChange: (double value) =>
                setState(() => sleepTime = value.toInt().clamp(5, 60)),
            min: 5,
            max: 60,
            initialValue: sleepTime.toDouble(),
          ),

          const SizedBox(
            height: 30,
          ),

          // quick access settings (buttons)
          SizedBox(
            height: 200,
            width: double.maxFinite,
            child: GridView.count(
              shrinkWrap: true,
              crossAxisCount: 3,
              children: List.generate(
                times.length,
                (index) => InkWell(
                  onTap: () => setState(() => sleepTime = times[index]),
                  child: Card(
                    child: Center(child: Text(times[index].toString())),
                  ),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}
