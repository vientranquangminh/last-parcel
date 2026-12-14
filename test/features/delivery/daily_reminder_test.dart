import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_template/features/delivery/data/model/daily_reminder_plan.dart';
import 'package:flutter_template/features/delivery/data/model/daily_share.dart';
import 'package:flutter_template/features/delivery/data/model/delivery_plan.dart';
import 'package:flutter_template/features/delivery/data/notifier/daily_challenge_notifier.dart';
import 'package:flutter_template/features/delivery/data/notifier/daily_reminder.dart';
import 'package:flutter_template/features/delivery/data/repository/daily_reminder_scheduler.dart';
import 'package:flutter_template/generated/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records reminders instead of showing notifications.
class FakeReminderScheduler implements DailyReminderScheduler {
  FakeReminderScheduler({this.allowed = true});

  final bool allowed;
  List<ScheduledReminder> scheduled = const [];
  var cancelled = 0;

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> schedule(
    List<ScheduledReminder> reminders,
    String channel,
  ) async => scheduled = reminders;

  @override
  Future<void> cancel() async {
    cancelled++;
    scheduled = const [];
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('reminders start today until the player plays', () {
    final morning = planReminders(
      now: DateTime(2026, 12, 14, 9),
      playedToday: false,
      streak: 4,
    );
    expect(morning.map((slot) => slot.at), [
      DateTime(2026, 12, 14, 18),
      DateTime(2026, 12, 15, 18),
      DateTime(2026, 12, 16, 18),
    ]);
    expect(morning.map((slot) => slot.streak), [4, 0, 0]);

    final played = planReminders(
      now: DateTime(2026, 12, 14, 9),
      playedToday: true,
      streak: 5,
    );
    expect(played.first.at, DateTime(2026, 12, 15, 18));
    expect(played.first.streak, 5);

    final evening = planReminders(
      now: DateTime(2026, 12, 14, 20),
      playedToday: false,
      streak: 4,
    );
    expect(evening.first.at, DateTime(2026, 12, 15, 18));
    expect(evening.first.streak, 0);
    expect(
      planReminders(
        now: DateTime(2026, 12, 31, 20),
        playedToday: true,
        streak: 1,
      ).first.at,
      DateTime(2027, 1, 1, 18),
    );
  });

  test('turning the reminder on schedules it and off cancels it', () async {
    SharedPreferences.setMockInitialValues({
      DailyChallengeNotifier.lastKey: '2026-12-14',
      DailyChallengeNotifier.streakKey: 3,
    });
    final scheduler = FakeReminderScheduler();
    final container = ProviderContainer(
      overrides: [
        dailyReminderSchedulerProvider.overrideWithValue(scheduler),
        challengeClockProvider.overrideWithValue(
          () => DateTime(2026, 12, 14, 9),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(await container.read(dailyReminderProvider.future), isFalse);
    final notifier = container.read(dailyReminderProvider.notifier);
    expect(await notifier.setEnabled(true), isTrue);
    expect(scheduler.scheduled, hasLength(3));
    expect(scheduler.scheduled.first.at.day, 15);
    expect(scheduler.scheduled.first.body, contains('3-day streak'));
    expect(
      (await SharedPreferences.getInstance()).getBool('daily_reminder'),
      isTrue,
    );
    expect(await notifier.setEnabled(false), isFalse);
    expect(scheduler.scheduled, isEmpty);
    expect(container.read(dailyReminderProvider).value, isFalse);
  });

  test('a refused permission leaves the reminder off', () async {
    final container = ProviderContainer(
      overrides: [
        dailyReminderSchedulerProvider.overrideWithValue(
          FakeReminderScheduler(allowed: false),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(dailyReminderProvider.future);
    expect(
      await container.read(dailyReminderProvider.notifier).setEnabled(true),
      isFalse,
    );
    expect(container.read(dailyReminderProvider).value, isFalse);
  });

  test('the share text shows the score without the route', () {
    final strings = lookupAppLocalizations(const Locale('en'));
    final plan = DeliveryPlan(
      stops: [
        DeliveryStop(_order('a', 30), 20),
        DeliveryStop(_order('b', 30), 40),
      ],
    );
    final text = dailyShareText(
      strings: strings,
      day: '2026-12-14',
      plan: plan,
      best: plan.profit * 2,
      streak: 6,
    );
    expect(text, contains('Daily 2026-12-14'));
    expect(text, contains('50% of the best route'));
    expect(text, contains('🟩🟥'));
    expect(text, contains('6-day streak'));
    expect(text, isNot(contains('a →')));
  });
}

/// Returns a test order to [id] due at [deadline] minutes.
DeliveryOrder _order(String id, int deadline) => DeliveryOrder(
  id: id,
  destinationNodeId: id,
  type: OrderType.values.first,
  size: 1,
  reward: 40,
  deadlineMinutes: deadline,
);
