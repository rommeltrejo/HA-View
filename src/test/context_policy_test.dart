import 'package:flutter_test/flutter_test.dart';
import 'package:ha_view/services/context_policy.dart';

void main() {
  test('validation mirrors the old context policy', () {
    expect(
      () => ContextPolicy.validate(
        const ContextPolicy(
          enabled: true,
          rules: [
            ContextRule(
              entityId: 'Binary_Sensor.x',
              state: 'on',
              mode: 'clock1',
            ),
          ],
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => ContextPolicy.validate(
        const ContextPolicy(
          enabled: true,
          rules: [
            ContextRule(
              entityId: 'binary_sensor.x',
              state: 'unknown',
              mode: 'clock1',
            ),
          ],
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => ContextPolicy.validate(
        const ContextPolicy(
          enabled: true,
          rules: [
            ContextRule(
              entityId: 'binary_sensor.x',
              state: 'on',
              mode: 'flow',
            ),
          ],
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => ContextPolicy.validate(
        const ContextPolicy(enabled: true, rules: []),
      ),
      throwsArgumentError,
    );
    expect(
      ContextPolicy.validate(
        const ContextPolicy(
          enabled: true,
          rules: [
            ContextRule(
              entityId: 'binary_sensor.x',
              state: 'on',
              mode: 'clock1',
            ),
          ],
        ),
      ).rules.single.entityId,
      'binary_sensor.x',
    );
    // Disabled with no rules is the default and is valid.
    expect(ContextPolicy.validate(ContextPolicy.defaults).enabled, isFalse);
  });

  test('a fresh matching sample wins over the fallback', () {
    var now = DateTime(2026, 10, 28, 12);
    final evaluator = ContextEvaluator(
      policy: const ContextPolicy(
        enabled: true,
        rules: [
          ContextRule(
            entityId: 'binary_sensor.x',
            state: 'on',
            mode: 'clock1',
          ),
        ],
      ),
      now: () => now,
    );
    evaluator.accept({'binary_sensor.x': 'on'});
    expect(evaluator.mode('flow'), 'clock1');
    // A non-matching state falls back.
    evaluator.accept({'binary_sensor.x': 'off'});
    expect(evaluator.mode('flow'), 'flow');
  });

  test('samples older than 15 seconds are ignored', () {
    var now = DateTime(2026, 10, 28, 12);
    final evaluator = ContextEvaluator(
      policy: const ContextPolicy(
        enabled: true,
        rules: [
          ContextRule(
            entityId: 'binary_sensor.x',
            state: 'on',
            mode: 'clock1',
          ),
        ],
      ),
      now: () => now,
    );
    evaluator.accept({'binary_sensor.x': 'on'});
    now = now.add(const Duration(seconds: 14));
    expect(evaluator.mode('flow'), 'clock1');
    now = now.add(const Duration(seconds: 2));
    expect(evaluator.mode('flow'), 'flow');
  });

  test('a manual choice wins for 15 minutes, then rules apply again',
      () {
    var now = DateTime(2026, 10, 28, 12);
    final evaluator = ContextEvaluator(
      policy: const ContextPolicy(
        enabled: true,
        rules: [
          ContextRule(
            entityId: 'binary_sensor.x',
            state: 'on',
            mode: 'clock1',
          ),
        ],
      ),
      now: () => now,
    );
    evaluator.accept({'binary_sensor.x': 'on'});
    evaluator.choose('clock2');
    expect(evaluator.mode('flow'), 'clock2');
    now = now.add(const Duration(minutes: 14, seconds: 59));
    expect(evaluator.mode('flow'), 'clock2');
    now = now.add(const Duration(seconds: 2));
    // The sample is long stale by now, so the fallback applies.
    expect(evaluator.mode('flow'), 'flow');
    evaluator.accept({'binary_sensor.x': 'on'});
    expect(evaluator.mode('flow'), 'clock1');
  });

  test('unknown/unavailable values and disabled policies never match',
      () {
    final evaluator = ContextEvaluator(
      policy: const ContextPolicy(
        enabled: true,
        rules: [
          ContextRule(
            entityId: 'binary_sensor.x',
            state: 'on',
            mode: 'clock1',
          ),
        ],
      ),
    );
    evaluator.accept({'binary_sensor.x': 'unknown'});
    expect(evaluator.mode('flow'), 'flow');
    evaluator.accept({'binary_sensor.x': 'unavailable'});
    expect(evaluator.mode('flow'), 'flow');
    final disabled = ContextEvaluator(policy: ContextPolicy.defaults);
    disabled.accept({'binary_sensor.x': 'on'});
    expect(disabled.mode('flow'), 'flow');
    expect(disabled.policy.ids(), isEmpty);
  });

  test('fromJson normalises old dashboard mode, falls back on junk',
      () {
    final parsed = ContextPolicy.fromJson({
      'enabled': true,
      'rules': [
        {'entity_id': 'binary_sensor.x', 'state': 'on', 'mode': 'dashboard'},
      ],
    });
    expect(parsed.rules.single.mode, 'ha');
    expect(ContextPolicy.fromJson('junk').enabled, isFalse);
  });
}
