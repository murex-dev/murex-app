/// The specialties the app offers, grouped, plus a way out for anyone whose
/// work is not on the list.
///
/// The rule here is that every entry is a job people are actually hired for,
/// named the way it is named in the market. A list invented to look complete
/// is worse than a short one: the person cannot find themselves in it, and the
/// employer cannot search for what they need. Anything real that is missing
/// goes through "تخصص آخر", which is stored as typed text next to the slug.
library;

class Specialty {
  const Specialty(this.slug, this.ar, this.en);

  final String slug;
  final String ar;
  final String en;
}

class SpecialtyGroup {
  const SpecialtyGroup(this.ar, this.en, this.items);

  final String ar;
  final String en;
  final List<Specialty> items;
}

/// The typed alternative. Stored in its own column so the curated slug keeps
/// its meaning for search and counts.
const String kOtherSpecialty = 'other';

const List<SpecialtyGroup> kSpecialtyGroups = <SpecialtyGroup>[
  SpecialtyGroup('تطوير وبرمجة', 'Development', <Specialty>[
    Specialty('web', 'تطوير مواقع', 'Web development'),
    Specialty('mobile', 'تطبيقات موبايل', 'Mobile apps'),
    Specialty('backend', 'سيرفرات وواجهات برمجة', 'Backend and APIs'),
    Specialty('fullstack', 'فول ستاك', 'Full stack'),
    Specialty('devops', 'ديف أوبس وسحابة', 'DevOps and cloud'),
    Specialty('qa', 'اختبار وجودة', 'Testing and QA'),
    Specialty('security', 'أمن سيبراني', 'Cybersecurity'),
    Specialty('data', 'تحليل بيانات', 'Data analysis'),
    Specialty('ai', 'ذكاء اصطناعي', 'AI and machine learning'),
    Specialty('game', 'تطوير ألعاب', 'Game development'),
  ]),
  SpecialtyGroup('تصميم', 'Design', <Specialty>[
    Specialty('uiux', 'تصميم واجهات وتجربة', 'UI and UX design'),
    Specialty('graphic', 'جرافيك وهوية بصرية', 'Graphic and brand design'),
    Specialty('motion', 'موشن جرافيك', 'Motion graphics'),
    Specialty('illustration', 'رسم وإليستريشن', 'Illustration'),
    Specialty('threed', 'ثري دي وأنيميشن', '3D and animation'),
  ]),
  SpecialtyGroup('محتوى', 'Content', <Specialty>[
    Specialty('copywriting', 'كتابة محتوى', 'Copywriting'),
    Specialty('translation', 'ترجمة', 'Translation'),
    Specialty('social_content', 'محتوى سوشيال ميديا', 'Social media content'),
    Specialty('voiceover', 'تعليق صوتي', 'Voice over'),
    Specialty('photo', 'تصوير', 'Photography'),
    Specialty('video_edit', 'مونتاج فيديو', 'Video editing'),
  ]),
  SpecialtyGroup('تسويق ومبيعات', 'Marketing and sales', <Specialty>[
    Specialty('digital_marketing', 'تسويق رقمي', 'Digital marketing'),
    Specialty('seo', 'تحسين محركات البحث', 'SEO'),
    Specialty('social_media', 'إدارة سوشيال ميديا', 'Social media management'),
    Specialty('ads', 'إعلانات مدفوعة', 'Paid ads'),
    Specialty('sales', 'مبيعات', 'Sales'),
  ]),
  SpecialtyGroup('أعمال وإدارة', 'Business and management', <Specialty>[
    Specialty('project_management', 'إدارة مشاريع', 'Project management'),
    Specialty('product', 'إدارة منتجات', 'Product management'),
    Specialty('accounting', 'محاسبة', 'Accounting'),
    Specialty('hr', 'موارد بشرية', 'Human resources'),
    Specialty('consulting', 'استشارات', 'Consulting'),
  ]),
  SpecialtyGroup('غير كده', 'Something else', <Specialty>[
    Specialty(kOtherSpecialty, 'تخصص آخر', 'Something else'),
  ]),
];

/// Every slug the database accepts, in picker order, then the legacy four that
/// rows written before this list still carry.
const List<String> kSpecialtySlugs = <String>[
  'web', 'mobile', 'backend', 'fullstack', 'devops', 'qa', 'security', 'data',
  'ai', 'game', 'uiux', 'graphic', 'motion', 'illustration', 'threed',
  'copywriting', 'translation', 'social_content', 'voiceover', 'photo',
  'video_edit', 'digital_marketing', 'seo', 'social_media', 'ads', 'sales',
  'project_management', 'product', 'accounting', 'hr', 'consulting',
  kOtherSpecialty,
  // kept so an older row still validates and still reads properly
  'developer', 'designer', 'marketing', 'content',
];

const Map<String, Specialty> _bySlug = <String, Specialty>{
  'developer': Specialty('developer', 'مبرمج', 'Developer'),
  'designer': Specialty('designer', 'مصمم', 'Designer'),
  'marketing': Specialty('marketing', 'تسويق', 'Marketing'),
  'content': Specialty('content', 'محتوى', 'Content'),
};

Specialty? specialtyBySlug(String? slug) {
  final key = slug?.trim() ?? '';
  if (key.isEmpty) return null;
  final legacy = _bySlug[key];
  if (legacy != null) return legacy;
  for (final group in kSpecialtyGroups) {
    for (final item in group.items) {
      if (item.slug == key) return item;
    }
  }
  return null;
}

/// What to show for a stored specialty. A slug we do not know is shown as it
/// is stored rather than hidden: an old row must not look empty.
String specialtyLabel(String? slug, {required bool arabic}) {
  final raw = slug?.trim() ?? '';
  if (raw.isEmpty) return '';
  final item = specialtyBySlug(raw);
  if (item == null) return raw;
  if (item.slug == kOtherSpecialty) return arabic ? 'تخصص آخر' : 'Something else';
  return arabic ? item.ar : item.en;
}

/// The typed specialty, when the person picked "تخصص آخر".
String specialtyOtherLabel(String? slug, String? other, {required bool arabic}) {
  final typed = other?.trim() ?? '';
  if (slug?.trim() == kOtherSpecialty && typed.isNotEmpty) return typed;
  return specialtyLabel(slug, arabic: arabic);
}

/// Same rules the database enforces, so the person is told before a round trip
/// instead of after it. Returns a localisation key, or null when it passes.
String? validateSpecialtyOther(String? value) {
  final text = (value ?? '').trim();
  if (text.length < 2) return 'specialtyOtherTooShort';
  if (text.length > 40) return 'specialtyOtherTooLong';
  if (_looksOffensive(text)) return 'specialtyOtherRejected';
  return null;
}

/// The same list and the same word-by-word rule the database applies, so the
/// person sees the refusal before a round trip instead of after it. Matching
/// substrings would be easier and would also refuse "أكسسوارات".
const List<String> _bannedWords = <String>[
  'كس', 'شرموط', 'شرموطة', 'عرص', 'خرا', 'طيز', 'زبر', 'نيك', 'قحب', 'قحبة',
  'لبوة', 'سكسي', 'متناك', 'خول', 'معرص',
  'fuck', 'fucking', 'shit', 'bitch', 'cunt', 'dick', 'pussy', 'whore', 'slut',
  'nigger', 'faggot', 'bastard',
];

bool _looksOffensive(String text) {
  var norm = text.toLowerCase();
  norm = norm.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
  norm = norm
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  final words = norm
      .split(RegExp(r'[^a-z0-9\u0621-\u064A]+'))
      .where((word) => word.isNotEmpty);
  for (final word in words) {
    if (_bannedWords.contains(word)) return true;
    for (final banned in _bannedWords) {
      if (banned.length > 3 && word.startsWith(banned)) return true;
    }
  }
  return false;
}
