// Media section: the web's routes.media presentation (six slides about the app sections, advancing every 5 s).
import 'dart:async';

import 'package:flutter/material.dart';

import '../core/i18n.dart';

class _Slide {
  const _Slide(this.title, this.text);
  final String title;
  final String text;
}

const List<_Slide> _slidesAr = [
  _Slide('تنظيم الحياة', 'يجمع هذا القسم أدوات تنظيم الحياة اليومية في مساحة واحدة، لمساعدة المستخدم على ترتيب مهامه وعاداته وملاحظاته وأهدافه. يتيح متابعة ما أُنجز وما يزال قيد التنفيذ، والاطلاع على التقدم بصورة واضحة، بما يساعد على إدارة الوقت والمسؤوليات وبناء روتين يومي أكثر انتظاماً.'),
  _Slide('الصحة واللياقة', 'يوفر هذا القسم مساحة لمتابعة جوانب الصحة واللياقة اليومية، مثل شرب الماء والنوم والتمارين والوزن. يساعد المستخدم على تسجيل عاداته ومؤشراته ومراجعة تطورها بمرور الوقت، لتكوين صورة أوضح عن نمط حياته الصحي وملاحظة التغيرات والإنجازات بصورة منظمة.'),
  _Slide('التقارير والحاسبة', 'يجمع هذا القسم أدوات وتقارير تساعد على عرض البيانات ومراجعتها وإجراء الحسابات اللازمة. يقدم نظرة منظمة على بعض المؤشرات والنتائج المرتبطة باستخدام التطبيق، ويساعد على فهم الأرقام ومقارنة القيم والوصول إلى ملخصات تسهّل متابعة المعلومات واتخاذ القرارات اليومية.'),
  _Slide('الدراسة', 'يوفر قسم الدراسة مساحة لتنظيم الأنشطة التعليمية ومتابعة التقدم الدراسي. يساعد على ترتيب المواد والمهام المرتبطة بالتعلم، ومراجعة ما تم إنجازه وما يحتاج إلى متابعة. صُمم ليكون مكاناً مركزياً يجمع أدوات الدراسة ضمن واجهة واضحة تدعم الاستمرارية والتركيز.'),
  _Slide('مختبر HTML', 'يقدم مختبر HTML مساحة مخصصة لكتابة وتجربة أكواد صفحات الويب باستخدام HTML وCSS وJavaScript. يتيح معاينة النتيجة داخل بيئة منفصلة، ما يساعد على التعلم والتجربة وفهم أثر التعديلات على الصفحة. وهو قسم موجّه لمن يرغب في استكشاف تطوير الويب عملياً.'),
  _Slide('مكتبة PDF', 'تتيح مكتبة PDF الاحتفاظ بملفات المستندات وعرضها والرجوع إليها من داخل التطبيق. تساعد على جمع ملفات القراءة والوثائق في مكان واحد، وتسهّل فتحها ومراجعتها عند الحاجة. صُممت لتكون مساحة منظمة للتعامل مع ملفات PDF دون التأثير على بقية أقسام التطبيق.'),
];

const List<_Slide> _slidesEn = [
  _Slide('Life Organization', 'This section brings everyday organization tools together in one place. It helps users arrange tasks, habits, notes and goals, review what has been completed and see what still needs attention. Its purpose is to make daily responsibilities easier to follow and support a more consistent personal routine.'),
  _Slide('Health & Fitness', 'This section provides a space to follow everyday health and fitness information, including water intake, sleep, exercise and weight. It helps users record habits and measurements and review how they change over time, offering a clearer view of personal wellness patterns and progress.'),
  _Slide('Reports & Calculator', 'This section brings together reporting and calculation tools for reviewing information and working with figures. It presents selected indicators and results in an organized format, helping users understand values, compare information and access concise summaries that support everyday decisions.'),
  _Slide('Study', 'The study section provides a dedicated space for organizing learning activities and following academic progress. It helps keep study-related items arranged and makes it easier to review completed work and items that still need attention, supporting consistency and focus.'),
  _Slide('HTML Playground', 'The HTML Playground is a space for writing and testing web code using HTML, CSS and JavaScript. It provides an isolated preview of the result, helping users learn, experiment and understand how code changes affect a page. It is intended for practical exploration of web development.'),
  _Slide('PDF Library', 'The PDF Library provides a place to keep, open and review PDF documents within the application. It helps gather reading materials and documents in one organized location, making them easier to access when needed while keeping this feature separate from the other application sections.'),
];

class MediaPage extends StatefulWidget {
  const MediaPage({super.key});

  @override
  State<MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends State<MediaPage> {
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Web: setInterval(…, 5000) moves to the next slide.
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % _slidesAr.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = I18n.ar;
    final slides = ar ? _slidesAr : _slidesEn;
    final slide = slides[_index];
    final n = slides.length;
    final count = '${(_index + 1).toString().padLeft(2, '0')} / ${n.toString().padLeft(2, '0')}';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(I18n.t('media'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(ar ? 'سيتم إضافة هذا القسم قريباً.' : 'This section will be added soon.',
                    textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  ar ? 'فيما يلي شرح عن أقسام التطبيق الحالية.' : 'Below is an overview of the application’s current sections.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 650),
          child: Card(
            key: ValueKey(_index),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(slide.title, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 10),
                  Text(slide.text, style: const TextStyle(height: 1.6)),
                  const SizedBox(height: 10),
                  Align(alignment: AlignmentDirectional.centerEnd, child: Text(count, style: const TextStyle(fontSize: 12))),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
