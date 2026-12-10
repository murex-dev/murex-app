import 'package:flutter_test/flutter_test.dart';
import 'package:murex_app/core/data/pilot_seed.dart';
import 'package:murex_app/core/data/talent_repository.dart';

PilotOpportunity _real(String id) => PilotOpportunity(
      id: id,
      title: 'فرصة حقيقية',
      clientName: 'صاحب عمل',
      specialty: 'developer',
      brief: '',
      budgetMin: 100,
      budgetMax: 100,
      durationDays: 3,
      proposals: 0,
    );

void main() {
  test('a real row never shares the list with a sample', () {
    final load = TalentRepository.opportunitiesFor(
      fromDatabase: [_real('11111111-1111-1111-1111-111111111111')],
      failed: false,
    );
    expect(load.failed, isFalse);
    expect(load.rows.length, 1);
    expect(load.rows.where((row) => row.isSeed), isEmpty);
  });

  test('an empty market stands the pilot rows in, marked as samples', () {
    final load =
        TalentRepository.opportunitiesFor(fromDatabase: const [], failed: false);
    expect(load.failed, isFalse);
    expect(load.rows, isNotEmpty);
    expect(load.rows.every((row) => row.isSeed), isTrue);
  });

  test('a failed read shows nothing rather than demo rows', () {
    final load =
        TalentRepository.opportunitiesFor(fromDatabase: const [], failed: true);
    expect(load.failed, isTrue);
    expect(load.rows, isEmpty);
  });
}
