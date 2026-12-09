// Seed rows for the pilot.
//
// Two surfaces in this app must never open empty: the person who works
// (بشتغل) and the person who needs work done (بشغّل). Where the database has
// the rows they are read from it; where a migration has not landed yet these
// tidy rows stand in, so the shape of the market is visible on the first open
// instead of a blank page.
//
// Every seed row is labelled as a seed by the screen that shows it, so nobody
// mistakes a sample name for a real person on the network.

/// A person who does the work, as the client side needs to compare them.
class PilotTalent {
  const PilotTalent({
    required this.id,
    required this.name,
    required this.specialty,
    required this.city,
    required this.headline,
    required this.rating,
    required this.reviewsCount,
    required this.completedWorks,
    required this.streakDays,
    required this.verified,
    this.skills = const [],
    this.available = true,
    this.isPro = false,
  });

  final String id;
  final String name;
  final String specialty;
  final String city;
  final String headline;
  final double rating;
  final int reviewsCount;
  final int completedWorks;
  final int streakDays;
  final bool verified;
  final List<String> skills;
  final bool available;

  /// Pro accounts rank above free ones in the provider list.
  final bool isPro;

  /// True while the row came from [pilotTalents] rather than the database.
  bool get isSeed => id.startsWith('seed-');
}

/// A need a business owner has posted.
class PilotOpportunity {
  const PilotOpportunity({
    required this.id,
    required this.title,
    required this.clientName,
    required this.specialty,
    required this.brief,
    required this.budgetMin,
    required this.budgetMax,
    required this.durationDays,
    required this.proposals,
    this.featured = false,
    this.mine = false,
    this.currency = 'ج.م',
  });

  final String id;
  final String title;
  final String clientName;
  final String specialty;
  final String brief;
  final int budgetMin;
  final int budgetMax;
  final int durationDays;
  final int proposals;
  final bool featured;

  /// Posted by the signed-in client, so it belongs on their own list.
  final bool mine;
  final String currency;

  bool get isSeed => id.startsWith('seed-');

  /// Written as a sentence, not as "a - b": a bare range reverses itself
  /// under RTL bidi and a person reads 12000 - 8000 as the wrong way round.
  String get budgetLabel => budgetMin == budgetMax || budgetMax == 0
      ? '$budgetMin $currency'
      : 'من $budgetMin لـ $budgetMax $currency';

  String get proposalsLabel => switch (proposals) {
        1 => 'عرض واحد',
        2 => 'عرضين',
        _ => '$proposals عروض',
      };
}

const pilotTalents = <PilotTalent>[
  PilotTalent(
    id: 'seed-t1',
    name: 'أحمد مصطفى',
    specialty: 'مطوّر Flutter',
    city: 'القاهرة',
    headline: 'تطبيقات موبايل من أول شاشة لحد المتجر',
    rating: 4.9,
    reviewsCount: 23,
    completedWorks: 19,
    streakDays: 41,
    verified: true,
    skills: ['Flutter', 'Firebase', 'REST'],
  ),
  PilotTalent(
    id: 'seed-t2',
    name: 'منة الله سامي',
    specialty: 'مصممة UI/UX',
    city: 'الإسكندرية',
    headline: 'واجهات عربية بتتقرأ من أول نظرة',
    rating: 4.8,
    reviewsCount: 17,
    completedWorks: 14,
    streakDays: 33,
    verified: true,
    skills: ['Figma', 'Design system', 'Prototyping'],
  ),
  PilotTalent(
    id: 'seed-t3',
    name: 'كريم عبد العزيز',
    specialty: 'مطوّر باك اند',
    city: 'القاهرة',
    headline: 'APIs وبنية بيانات بتكبر مع المشروع',
    rating: 4.7,
    reviewsCount: 12,
    completedWorks: 11,
    streakDays: 28,
    verified: false,
    skills: ['Node.js', 'Postgres', 'Supabase'],
  ),
  PilotTalent(
    id: 'seed-t4',
    name: 'سلمى فتحي',
    specialty: 'كاتبة محتوى',
    city: 'المنصورة',
    headline: 'محتوى عربي بيبيع من غير مبالغة',
    rating: 4.6,
    reviewsCount: 9,
    completedWorks: 8,
    streakDays: 19,
    verified: false,
    skills: ['Copywriting', 'SEO'],
  ),
  PilotTalent(
    id: 'seed-t5',
    name: 'يوسف الشريف',
    specialty: 'مطوّر ويب',
    city: 'الجيزة',
    headline: 'لاندينج بيدج سريعة وجاهزة للقياس',
    rating: 4.4,
    reviewsCount: 6,
    completedWorks: 7,
    streakDays: 12,
    verified: false,
    skills: ['React', 'Next.js', 'Tailwind'],
  ),
  PilotTalent(
    id: 'seed-t6',
    name: 'نور الدين حسن',
    specialty: 'مسوّق أداء',
    city: 'القاهرة',
    headline: 'حملات بميزانية صغيرة وأرقام واضحة',
    rating: 4.5,
    reviewsCount: 8,
    completedWorks: 9,
    streakDays: 24,
    verified: true,
    skills: ['Meta Ads', 'Google Ads', 'Analytics'],
  ),
  PilotTalent(
    id: 'seed-t7',
    name: 'هبة رمضان',
    specialty: 'مصممة موشن',
    city: 'طنطا',
    headline: 'فيديوهات قصيرة للمنتج على السوشيال',
    rating: 4.3,
    reviewsCount: 4,
    completedWorks: 5,
    streakDays: 9,
    verified: false,
    skills: ['After Effects', 'Premiere'],
    available: false,
  ),
  PilotTalent(
    id: 'seed-t8',
    name: 'محمود عادل',
    specialty: 'مهندس اختبار',
    city: 'الإسماعيلية',
    headline: 'اختبارات تلقائية قبل كل إصدار',
    rating: 4.2,
    reviewsCount: 3,
    completedWorks: 4,
    streakDays: 7,
    verified: false,
    skills: ['Flutter test', 'Playwright'],
  ),
];

const pilotOpportunities = <PilotOpportunity>[
  PilotOpportunity(
    id: 'seed-o1',
    title: 'تطبيق توصيل لمطعم صغير',
    clientName: 'مطعم الزيتون',
    specialty: 'مطوّر Flutter',
    brief: 'قائمة، سلة، وطلب بيوصل على واتساب. المدة شهر.',
    budgetMin: 8000,
    budgetMax: 12000,
    durationDays: 30,
    proposals: 4,
    featured: true,
  ),
  PilotOpportunity(
    id: 'seed-o2',
    title: 'هوية بصرية لمشروع ناشئ',
    clientName: 'شركة نقطة',
    specialty: 'مصممة UI/UX',
    brief: 'لوجو، ألوان، وخطوط، ودليل استخدام قصير.',
    budgetMin: 4000,
    budgetMax: 6000,
    durationDays: 14,
    proposals: 6,
  ),
  PilotOpportunity(
    id: 'seed-o3',
    title: 'لاندينج بيدج لحملة إطلاق',
    clientName: 'ورشة خشب',
    specialty: 'مطوّر ويب',
    brief: 'صفحة واحدة، فورم طلب، وربط بواتساب.',
    budgetMin: 2500,
    budgetMax: 3500,
    durationDays: 7,
    proposals: 2,
  ),
  PilotOpportunity(
    id: 'seed-o4',
    title: 'إدارة صفحات لمدة شهر',
    clientName: 'عيادة د. سامي',
    specialty: 'كاتبة محتوى',
    brief: '١٢ بوست + ردود على الرسايل.',
    budgetMin: 3000,
    budgetMax: 4500,
    durationDays: 30,
    proposals: 3,
  ),
  PilotOpportunity(
    id: 'seed-o5',
    title: 'ربط متجر ببوابة دفع',
    clientName: 'مشغل هدايا',
    specialty: 'مطوّر باك اند',
    brief: 'تكامل مع بوابة دفع محلية وتجربة شراء كاملة.',
    budgetMin: 5000,
    budgetMax: 7000,
    durationDays: 21,
    proposals: 1,
  ),
];

/// The client's own postings, so "فرصي" has something to show on a first open.
const pilotMyOpportunities = <PilotOpportunity>[
  PilotOpportunity(
    id: 'seed-m1',
    title: 'موقع بسيط لمشروعي',
    clientName: 'أنا',
    specialty: 'مطوّر ويب',
    brief: '٥ صفحات، عربي، وسرعة تحميل عالية.',
    budgetMin: 3000,
    budgetMax: 5000,
    durationDays: 14,
    proposals: 3,
    mine: true,
  ),
  PilotOpportunity(
    id: 'seed-m2',
    title: 'تصميم شاشات تطبيق',
    clientName: 'أنا',
    specialty: 'مصممة UI/UX',
    brief: '١٢ شاشة بنمط واحد وقابل للتطبيق.',
    budgetMin: 4000,
    budgetMax: 6000,
    durationDays: 20,
    proposals: 1,
    mine: true,
  ),
];
