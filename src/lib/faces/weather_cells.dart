part of 'weather_app.dart';

/// Forecast rows and condition cells for the Weather app,
/// split out of the app file.
extension _WeatherCells on _WeatherAppViewState {
  Widget _row(ForecastRow row, {required bool daily}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              daily ? _dayLabel(row.datetime) : _hourLabel(row.datetime),
              style: const TextStyle(color: Colors.white, fontSize: 20),
            ),
          ),
          // A Material icon, not the unicode glyph —
          // the glyph can render as a box on a device without a
          // symbol font.
          Icon(
            conditionIconData(row.condition),
            color: Colors.white70,
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              conditionLabel(row.condition),
              style: const TextStyle(color: Colors.white70, fontSize: 20),
            ),
          ),
          if (row.precipitationProbability != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                '${row.precipitationProbability!.round()}%',
                style: const TextStyle(color: Colors.white54, fontSize: 20),
              ),
            ),
          Text(
            daily && row.low != null
                ? '${row.low!.round()}° / ${row.temperature.round()}°'
                : '${row.temperature.round()}°',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _hourCell({
    required String label,
    required String? condition,
    required double temperature,
  }) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
        const SizedBox(height: 14),
        Icon(
          conditionIconData(condition),
          color: condition == 'sunny' ? Colors.amber : Colors.white,
          size: 32,
        ),
        const SizedBox(height: 14),
        Text(
          '${temperature.round()}°',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  /// One cell of the precipitation strip: hour on top,
  /// droplet in the middle, percent below — same big
  /// sizes as the temperature cells. Null (no HA value)
  /// shows a dash, never an invented 0%.
  Widget _precipCell({required String label, required double? value}) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
        const SizedBox(height: 14),
        const Icon(Icons.water_drop, color: Colors.lightBlue, size: 32),
        const SizedBox(height: 14),
        Text(
          value == null ? '—' : '${value.round()}%',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  /// One segment of the Conditions toggle, Apple style:
  /// white icons on a lighter-blue pill; selected segment
  /// is a slightly lighter blue, not a white pill with a
  /// black icon. Wind is greyed out and untappable (n/a).
  Widget _toggleSegment({
    required IconData icon,
    required bool selected,
    required bool enabled,
    required void Function()? onTap,
  }) {
    final child = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: selected
            ? Colors.white.withValues(alpha: 0.25)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(
        icon,
        color: enabled ? Colors.white : Colors.white30,
        size: 28,
      ),
    );
    if (!enabled || onTap == null) return child;
    return GestureDetector(onTap: onTap, child: child);
  }

  /// A Conditions row spread across the full panel width:
  /// cells share the width equally when they fit, so the
  /// row fills the container instead of bunching left.
  /// Longer strips (over 12 cells) scroll with big cells.
  Widget _conditionsStrip({required List<Widget> cells}) {
    if (cells.length <= 12) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final cell in cells) Expanded(child: cell),
        ],
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final cell in cells)
            SizedBox(width: 110, child: cell),
        ],
      ),
    );
  }

  String _hourLabelCompact(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final suffix = date.hour < 12 ? 'AM' : 'PM';
    return '$hour$suffix';
  }
}
