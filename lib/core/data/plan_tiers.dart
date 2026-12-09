/// The plans on sale, and what each one actually turns on in the app.
///
/// Each card lists only what its tier adds above the one below it, and a tier
/// only lists a feature the code gates. Anything not built yet stays off this
/// list, so nothing on the screen is a promise the app cannot keep.
enum PlanTier { free, pro, proPlus, business }

class PlanSpec {
  const PlanSpec({
    required this.tier,
    required this.name,
    required this.monthly,
    required this.yearly,
    required this.proposals,
    required this.featured,
    required this.ranking,
    required this.boosts,
    required this.badge,
    required this.features,
    this.inherits,
    this.recommended = false,
  });

  final PlanTier tier;
  final String name;

  /// Egyptian pounds. Yearly is two months free.
  final int monthly;
  final int yearly;

  final int proposals;
  final int featured;
  final double ranking;

  /// Opportunity boosts a month; 999 means no limit.
  final int boosts;

  final bool badge;
  final List<String> features;

  /// The line above the list: what this tier inherits from the one below.
  final String? inherits;
  final bool recommended;

  int get perMonthOnYearly => (yearly / 12).round();

  int get yearlySaving => monthly * 12 - yearly;

  String get proposalsLabel => proposals >= 999 ? 'بلا حد' : '$proposals';

  String get boostsLabel => boosts >= 999 ? 'بلا حد' : '$boosts';
}

const kPlanTiers = <PlanSpec>[
  PlanSpec(
    tier: PlanTier.pro,
    name: 'برو',
    monthly: 49,
    yearly: 490,
    proposals: 20,
    featured: 3,
    ranking: 0.8,
    boosts: 1,
    badge: true,
    inherits: 'كل اللي في مجاني',
    features: [
      '20 عرض في الشهر',
      'الفرص المميزة كلها',
      'أولوية في الترتيب',
      'شارة التوثيق',
      'تعزيز فرصة واحدة في الشهر',
    ],
  ),
  PlanSpec(
    tier: PlanTier.proPlus,
    name: 'برو بلس',
    monthly: 99,
    yearly: 990,
    proposals: 50,
    featured: 6,
    ranking: 1.6,
    boosts: 3,
    badge: true,
    recommended: true,
    inherits: 'كل اللي في برو',
    features: [
      '50 عرض في الشهر',
      '3 تعزيزات في الشهر',
      'ترتيب أعلى من برو',
      '6 فرص مميزة',
    ],
  ),
  PlanSpec(
    tier: PlanTier.business,
    name: 'أعمال',
    monthly: 199,
    yearly: 1990,
    proposals: 999,
    featured: 12,
    ranking: 2.4,
    boosts: 999,
    badge: true,
    inherits: 'كل اللي في برو بلس',
    features: [
      'عروض بلا حد',
      'تعزيزات بلا حد',
      'أعلى ترتيب في النتايج',
      '12 فرصة مميزة',
    ],
  ),
];

const kFreeProposals = 5;
const kFreePreview = 3;
const kFreeBoosts = 0;
