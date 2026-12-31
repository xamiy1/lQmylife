// Exercise library, generated from life-app/index.html (EX_DB_AR and EX_DB_EN).
// Same order and content as the web app. Do not edit by hand.

class Exercise {
  const Exercise(this.name, this.cat, this.muscles, this.equip, this.diff, this.desc, this.tip);
  final String name;
  final String cat;
  final String muscles;
  final String equip;
  final int diff;
  final String desc;
  final String tip;
}

const List<Exercise> exerciseDbAr = [
  Exercise('تمرين الضغط العادي', 'chest', 'الصدر، الترايسبس', 'وزن الجسم', 2, 'تمرين أساسي لبناء عضلات الصدر.', 'حافظ على استقامة جسمك.'),
  Exercise('بنش برس بالبار', 'chest', 'الصدر', 'بار', 3, 'أنزل البار لصدرك ثم ارفعه.', 'تأكد من وجود مساعد.'),
  Exercise('العقلة الأمامية', 'back', 'الظهر', 'بار عقلة', 3, 'اسحب جسمك حتى يصل ذقنك للبار.', 'ابدأ بقبضة واسعة.'),
  Exercise('سحب البار المنحني', 'back', 'الظهر', 'بار', 2, 'انحن واسحب البار نحو بطنك.', 'حافظ على استقامة ظهرك.'),
  Exercise('الرفعة الميتة', 'back', 'الظهر، الأرجل', 'بار', 3, 'ارفع البار من الأرض.', 'تعلّم الحركة قبل الوزن الثقيل.'),
  Exercise('القرفصاء (سكوات)', 'legs', 'الفخذ، الأرداف', 'وزن الجسم', 2, 'انزل كأنك تجلس على كرسي.', 'الركبة لا تتجاوز الأصابع.'),
  Exercise('القرفصاء بالبار', 'legs', 'الفخذ، الأرداف', 'بار', 3, 'ضع البار على كتفيك وانزل.', 'أهم تمرين لبناء الأرجل.'),
  Exercise('الطعنات', 'legs', 'الفخذ، الأرداف', 'وزن الجسم', 2, 'خطوة للأمام وانزل.', 'حافظ على استقامة جسمك.'),
  Exercise('الضغط بالأرجل', 'legs', 'الفخذ', 'جهاز', 2, 'اجلس وادفع الأوزان.', 'آمن للظهر.'),
  Exercise('رفع الأثقال للأعلى', 'shoulders', 'الأكتاف', 'بار/دمبل', 2, 'ارفع الوزن من كتفيك للأعلى.', 'لا تقوس ظهرك.'),
  Exercise('الرفرفة الجانبية', 'shoulders', 'الكتف الجانبي', 'دمبل', 2, 'ارفع ذراعيك على الجانبين.', 'حافظ على ثبات جسمك.'),
  Exercise('بايسبس بالبار', 'arms', 'البايسبس', 'بار', 2, 'ارفع البار بثني الكوع.', 'لا تحرك كتفك.'),
  Exercise('بايسبس بالدمبل', 'arms', 'البايسبس', 'دمبل', 2, 'نفس السابق بالدمبل.', 'التبديل يمنح تركيزاً أفضل.'),
  Exercise('ترايسبس ديبس', 'arms', 'الترايسبس', 'متوازي', 3, 'انزل بجسمك ثم ارفع.', 'ممتاز للترايسبس.'),
  Exercise('ترايسبس بالكابل', 'arms', 'الترايسبس', 'كابل', 2, 'ادفع للأمام للأسفل.', 'ثبّت مرفقيك.'),
  Exercise('الكرانش العادي', 'abs', 'البطن العلوي', 'وزن الجسم', 1, 'ارفع الجزء العلوي من جسمك.', 'لا تشد رقبتك.'),
  Exercise('البلانك', 'abs', 'كامل البطن', 'وزن الجسم', 2, 'استند على ساعديك.', 'تنفس بشكل طبيعي.'),
  Exercise('الدراجة الهوائية', 'abs', 'البطن الكامل', 'وزن الجسم', 2, 'لمس الكوع للركبة المعاكسة.', 'أفضل تمرين للبطن.'),
  Exercise('المشي السريع', 'cardio', 'كامل الجسم', 'لا شيء', 1, 'مشي 30-60 دقيقة.', 'الأفضل للحرق الدهني.'),
  Exercise('الجري', 'cardio', 'الساقين', 'لا شيء', 2, 'جري 20-40 دقيقة.', 'ابدأ بالبطيء.'),
  Exercise('القفز بالحبل', 'cardio', 'الساقين', 'حبل', 2, 'اقفز 5-15 دقيقة.', 'تمرين كامل.'),
  Exercise('البيربي', 'cardio', 'كامل الجسم', 'لا شيء', 3, 'ضغط + قفزة + قرفصاء.', 'أحد أفضل تمارين الحرق.'),
  Exercise('السباحة', 'cardio', 'كامل الجسم', 'مسبح', 2, 'السباحة 30-60 دقيقة.', 'مثالية للجسم كله.'),
  Exercise('تمدد الرقبة', 'flex', 'الرقبة', 'لا شيء', 1, 'أدر رأسك ببطء.', '20-30 ثانية لكل اتجاه.'),
  Exercise('وضعية الطفل', 'flex', 'الظهر', 'سجادة', 1, 'اجلس وانحن للأمام.', 'استرخِ وتنفس.'),
  Exercise('وضعية الكوبرا', 'flex', 'البطن', 'سجادة', 1, 'ارفع صدرك بيديك.', 'لا ترفع أكثر من قدرتك.'),
];

const List<Exercise> exerciseDbEn = [
  Exercise('Push-up', 'chest', 'Chest, Triceps', 'Body weight', 2, 'Basic chest exercise.', 'Keep body straight.'),
  Exercise('Bench Press', 'chest', 'Chest', 'Barbell', 3, 'Lower bar to chest then press.', 'Ensure a spotter.'),
  Exercise('Pull-ups', 'back', 'Lats', 'Bar', 3, 'Pull body until chin clears bar.', 'Start with wide grip.'),
  Exercise('Bent-over Row', 'back', 'Back', 'Barbell', 2, 'Bend and pull bar.', 'Keep back straight.'),
  Exercise('Deadlift', 'back', 'Back, Legs', 'Barbell', 3, 'Lift bar from floor.', 'Learn form first.'),
  Exercise('Squat', 'legs', 'Thighs, Glutes', 'Body weight', 2, 'Lower as if sitting.', 'Knee behind toes.'),
  Exercise('Barbell Squat', 'legs', 'Thighs', 'Barbell', 3, 'Bar on shoulders and squat.', 'Top leg builder.'),
  Exercise('Lunges', 'legs', 'Thighs', 'Body weight', 2, 'Step forward, lower.', 'Keep body straight.'),
  Exercise('Leg Press', 'legs', 'Thighs', 'Machine', 2, 'Sit and push.', 'Safe for back.'),
  Exercise('Overhead Press', 'shoulders', 'Shoulders', 'Barbell', 2, 'Lift from shoulders to overhead.', 'Don\'t arch back.'),
  Exercise('Lateral Raise', 'shoulders', 'Side delts', 'Dumbbell', 2, 'Raise arms to sides.', 'Keep body stable.'),
  Exercise('Barbell Curl', 'arms', 'Biceps', 'Barbell', 2, 'Curl bar with elbow.', 'Don\'t move shoulders.'),
  Exercise('Dumbbell Curl', 'arms', 'Biceps', 'Dumbbell', 2, 'Alternate curls.', 'Better focus.'),
  Exercise('Triceps Dips', 'arms', 'Triceps', 'Parallel bars', 3, 'Lower body then push.', 'Great for triceps.'),
  Exercise('Cable Pushdown', 'arms', 'Triceps', 'Cable', 2, 'Push down.', 'Fix elbows.'),
  Exercise('Crunches', 'abs', 'Upper abs', 'Body weight', 1, 'Lift upper body.', 'Don\'t pull neck.'),
  Exercise('Plank', 'abs', 'Full abs', 'Body weight', 2, 'Rest on forearms.', 'Breathe naturally.'),
  Exercise('Bicycle', 'abs', 'Full abs', 'Body weight', 2, 'Elbow to opposite knee.', 'Best abs exercise.'),
  Exercise('Brisk Walk', 'cardio', 'Full body', 'None', 1, 'Walk 30-60 min.', 'Best for fat burn.'),
  Exercise('Running', 'cardio', 'Legs', 'None', 2, 'Run 20-40 min.', 'Start slow.'),
  Exercise('Jump Rope', 'cardio', 'Legs', 'Rope', 2, 'Jump 5-15 min.', 'Full workout.'),
  Exercise('Burpees', 'cardio', 'Full body', 'None', 3, 'Push-up + jump + squat.', 'Top burner.'),
  Exercise('Swimming', 'cardio', 'Full body', 'Pool', 2, 'Swim 30-60 min.', 'Whole body.'),
  Exercise('Neck Stretch', 'flex', 'Neck', 'None', 1, 'Rotate head slowly.', '20-30s each side.'),
  Exercise('Child Pose', 'flex', 'Back', 'Mat', 1, 'Sit and bend forward.', 'Relax and breathe.'),
  Exercise('Cobra Pose', 'flex', 'Abs', 'Mat', 1, 'Lift chest with hands.', 'Don\'t over-lift.'),
];
