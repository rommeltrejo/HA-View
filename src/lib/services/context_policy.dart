import 'app_log.dart';

/// State-based face rules, mirroring the old desktop
/// context-policy.js: show a face when an existing Home Assistant
/// entity has an exact matching state.
///
/// Kept for stored-data compatibility only. No
/// Settings UI edits a policy anymore and auto-switching is
/// disabled, so a stored policy never switches faces; the live
/// evaluator still records samples but the app shell never acts
/// on them.
///
/// Old rules: at most 32, each with an entity_id, an exact nonempty
/// state (never 'unknown' or 'unavailable'), and a mode restricted
/// to the dashboard and the two clocks. The old mode 'dashboard'
/// is the HA face here, stored as 'ha' (fromJson still accepts
/// 'dashboard' and normalises it).
///
/// Priority, as in the old policy: a manual face choice wins for
/// 15 minutes, then a fresh state-rule match (samples expire after
/// 15 seconds), then the caller's fallback (the schedule).
/// Rules apply only while idle — the caller decides that; this
/// class only evaluates samples. Pure logic, no widgets, no HA
/// traffic, so it is unit-testable.
class ContextRule {
  const ContextRule({
    required this.entityId,
    required this.state,
    required this.mode,
  });

  final String entityId;
  final String state;

  /// 'ha' (dashboard), 'clock1', or 'clock2' only, per the old policy.
  final String mode;

  Map<String, dynamic> toJson() => {
        'entity_id': entityId,
        'state': state,
        'mode': mode,
      };

  static ContextRule fromJson(Map<String, dynamic> json) {
    final entityId = json['entity_id'];
    final state = json['state'];
    final mode = json['mode'];
    if (entityId is! String || state is! String || mode is! String) {
      throw ArgumentError(
        'Each rule needs an entity_id, exact state, and a face.',
      );
    }
    return ContextRule(entityId: entityId, state: state, mode: mode);
  }
}

class ContextPolicy {
  const ContextPolicy({required this.enabled, required this.rules});

  static const maxRules = 32;

  /// Samples older than this are ignored.
  static const freshMs = 15000;

  /// A manual face choice wins for this long.
  static const manualMs = 15 * 60 * 1000;

  /// Modes the old policy allows. 'ha' is the dashboard.
  static const allowedModes = {'ha', 'clock1', 'clock2'};

  static const defaults = ContextPolicy(enabled: false, rules: []);

  final bool enabled;
  final List<ContextRule> rules;

  static final _entityPattern =
      RegExp(r'^[a-z][a-z0-9_]*\.[a-z0-9_]+$');

  /// Validates a policy and returns a normalised copy. Throws
  /// ArgumentError with a plain message on any violation, mirroring
  /// the old validate() errors.
  static ContextPolicy validate(ContextPolicy policy) {
    if (policy.rules.length > maxRules) {
      throw ArgumentError(
        'Expected at most 32 ordered rules.',
      );
    }
    final rules = policy.rules.map((rule) {
      if (!_entityPattern.hasMatch(rule.entityId) ||
          rule.entityId.length > 255 ||
          rule.state.isEmpty ||
          rule.state.length > 255 ||
          rule.state == 'unknown' ||
          rule.state == 'unavailable' ||
          !allowedModes.contains(rule.mode)) {
        throw ArgumentError(
          'Each rule needs an entity_id, exact nonempty state '
          '(not unknown/unavailable), and dashboard/clock1/clock2.',
        );
      }
      return rule;
    }).toList();
    if (policy.enabled && rules.isEmpty) {
      throw ArgumentError('Enable requires at least one rule.');
    }
    return ContextPolicy(enabled: policy.enabled, rules: rules);
  }

  /// Parses stored JSON; anything unparseable or invalid falls back
  /// to disabled with no rules, so a corrupt policy never blocks
  /// startup.
  static ContextPolicy fromJson(dynamic json) {
    try {
      if (json is! Map<String, dynamic>) return defaults;
      final rulesRaw = json['rules'];
      final rules = <ContextRule>[];
      if (rulesRaw is List) {
        for (final raw in rulesRaw) {
          if (raw is Map<String, dynamic>) {
            var rule = ContextRule.fromJson(raw);
            if (rule.mode == 'dashboard') {
              rule = ContextRule(
                entityId: rule.entityId,
                state: rule.state,
                mode: 'ha',
              );
            }
            rules.add(rule);
          }
        }
      }
      return validate(ContextPolicy(
        enabled: json['enabled'] is bool
            ? json['enabled'] as bool
            : false,
        rules: rules,
      ));
    } catch (e) {
      AppLog.warn('settings', 'context policy parse failed', e);
      return defaults;
    }
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'rules': rules.map((rule) => rule.toJson()).toList(),
      };

  ContextPolicy copyWith({bool? enabled, List<ContextRule>? rules}) {
    return ContextPolicy(
      enabled: enabled ?? this.enabled,
      rules: rules ?? this.rules,
    );
  }

  /// Entity ids the policy needs samples for (empty when disabled).
  List<String> ids() {
    if (!enabled) return [];
    return rules.map((rule) => rule.entityId).toSet().toList();
  }
}

/// The live evaluation half of a ContextPolicy: holds the latest
/// sample and the manual override. Kept separate from the stored
/// policy so tests can drive time without storage.
class ContextEvaluator {
  ContextEvaluator({required this.policy, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  ContextPolicy policy;

  DateTime? _sampleAt;
  Map<String, String> _values = {};
  String? _manualMode;
  DateTime? _manualUntil;

  void updatePolicy(ContextPolicy next) {
    policy = ContextPolicy.validate(next);
    _sampleAt = null;
    _values = {};
    _manualMode = null;
    _manualUntil = null;
  }

  /// Accepts a fresh sample: only the policy's entity ids, only
  /// scalar string states, never 'unknown'/'unavailable' — the old
  /// policy copies only requested scalar values, never the hass
  /// object, attributes, or credentials.
  void accept(Map<String, String> values) {
    if (!policy.enabled) {
      _sampleAt = null;
      _values = {};
      return;
    }
    final kept = <String, String>{};
    for (final id in policy.ids()) {
      final value = values[id];
      if (value != null &&
          value.isNotEmpty &&
          value.length <= 255 &&
          value != 'unknown' &&
          value != 'unavailable') {
        kept[id] = value;
      }
    }
    _sampleAt = _now();
    _values = kept;
  }

  /// Records a manual face choice, which wins for 15 minutes.
  /// Only the policy's modes count; anything else is ignored.
  void choose(String faceId) {
    if (!policy.enabled) return;
    if (!ContextPolicy.allowedModes.contains(faceId)) return;
    _manualMode = faceId;
    _manualUntil = _now().add(
      const Duration(milliseconds: ContextPolicy.manualMs),
    );
  }

  /// The face the policy wants now, or [fallback] when no rule
  /// applies. A manual choice wins while it lasts, then a fresh
  /// matching sample, then the fallback.
  String? mode(String? fallback) {
    if (!policy.enabled) {
      _manualMode = null;
      _manualUntil = null;
      return fallback;
    }
    final now = _now();
    if (_manualMode != null &&
        _manualUntil != null &&
        now.isBefore(_manualUntil!)) {
      return _manualMode;
    }
    _manualMode = null;
    _manualUntil = null;
    if (_sampleAt != null &&
        !now.isBefore(_sampleAt!) &&
        now.difference(_sampleAt!).inMilliseconds <
            ContextPolicy.freshMs) {
      for (final rule in policy.rules) {
        if (_values[rule.entityId] == rule.state) return rule.mode;
      }
    }
    return fallback;
  }
}
