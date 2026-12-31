// Tip lists from the web app (index.html): STUDY_TIPS (rotating timer tips) and SECTIONS[5].tips / tips_en
// (the study dashboard tips card). Text is copied verbatim.
import 'dart:math';

const List<String> studyTimerTipsAr = [
  'اقرأ في مكان هادئ.',
  'العناوين الفرعية أولاً.',
  'ابحث عن معاني الكلمات.',
  'اقرأ بصوت مسموع.',
  'ظلّل الأفكار الرئيسية.',
  'لخّص كل فصل.',
  'الفهم أهم من الحفظ.',
  'قيّم تقدمك أسبوعياً.',
  'راجع بعد 24 ساعة.',
  'استراحة 5/25.',
];

const List<String> studyTimerTipsEn = [
  'Read in a quiet place.',
  'Subtitles first.',
  'Look up word meanings.',
  'Read aloud.',
  'Highlight key ideas.',
  'Summarize each chapter.',
  'Understanding > memorizing.',
  'Assess progress weekly.',
  'Review after 24h.',
  'Break 5/25.',
];

const List<String> studySectionTipsAr = [
  'بومودورو 25+5.',
  'راجع قبل النوم.',
  'اشرح ما تعلمته.',
  'اكتب بخط اليد.',
  'قسّم المادة.',
  'ابدأ بالأصعب.',
  'استراحة كل 25 دقيقة.',
  'أبعد الهاتف.',
  'مكان مخصص.',
  'نم 7-8 ساعات.',
];

const List<String> studySectionTipsEn = [
  'Pomodoro 25+5.',
  'Review before sleep.',
  'Teach what you learned.',
  'Write by hand.',
  'Break the material.',
  'Start hardest.',
  'Break every 25 min.',
  'Away from phone.',
  'Dedicated space.',
  'Sleep 7-8 hours.',
];

/// Returns a shuffled copy of [source], capped at [count] (web getRandomTips).
List<String> shuffledTips(List<String> source, [int count = 10]) {
  final list = List<String>.from(source)..shuffle(Random());
  return list.take(count).toList();
}
