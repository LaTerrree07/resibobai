/// Imported-date presets for Library and Search.
enum ImportDatePreset { allTime, today, last7Days, thisMonth, custom }

/// Date-range bounds in UTC milliseconds: inclusive [fromMs] and exclusive
/// [toMs], computed from local calendar days so the whole ending local day is
/// included.
typedef ImportDateBounds = ({int? fromMs, int? toMs});

/// Immutable imported-date filter. Uses actual import timestamps only.
class ImportDateFilter {
  const ImportDateFilter.allTime()
    : preset = ImportDatePreset.allTime,
      start = null,
      end = null;

  const ImportDateFilter._preset(this.preset) : start = null, end = null;

  const ImportDateFilter.today() : this._preset(ImportDatePreset.today);
  const ImportDateFilter.last7Days()
    : this._preset(ImportDatePreset.last7Days);
  const ImportDateFilter.thisMonth()
    : this._preset(ImportDatePreset.thisMonth);

  /// Custom range with inclusive local calendar start and end days.
  const ImportDateFilter.custom({required DateTime this.start, required DateTime this.end})
    : preset = ImportDatePreset.custom;

  final ImportDatePreset preset;
  final DateTime? start;
  final DateTime? end;

  bool get isActive => preset != ImportDatePreset.allTime;

  /// Null when the range is valid; otherwise a user-facing validation message.
  String? get validationError {
    if (preset != ImportDatePreset.custom) return null;
    if (start == null || end == null) return 'Choose a start date and an end date.';
    if (dayOf(start!).isAfter(dayOf(end!))) {
      return 'Start date must be on or before the end date.';
    }
    return null;
  }

  bool get isValid => validationError == null;

  /// Local calendar day with the time of day removed.
  static DateTime dayOf(DateTime value) {
    final DateTime local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static int _utcMs(DateTime localDay) =>
      DateTime(localDay.year, localDay.month, localDay.day)
          .toUtc()
          .millisecondsSinceEpoch;

  /// Resolves local calendar boundaries to UTC milliseconds. [now] is
  /// injectable for tests; it is treated in local time.
  ImportDateBounds resolveBounds({DateTime? now}) {
    final DateTime localNow = (now ?? DateTime.now()).toLocal();
    final DateTime today = DateTime(localNow.year, localNow.month, localNow.day);
    switch (preset) {
      case ImportDatePreset.allTime:
        return (fromMs: null, toMs: null);
      case ImportDatePreset.today:
        return (
          fromMs: _utcMs(today),
          toMs: _utcMs(DateTime(today.year, today.month, today.day + 1)),
        );
      case ImportDatePreset.last7Days:
        // Today plus the previous six local calendar days.
        return (
          fromMs: _utcMs(DateTime(today.year, today.month, today.day - 6)),
          toMs: _utcMs(DateTime(today.year, today.month, today.day + 1)),
        );
      case ImportDatePreset.thisMonth:
        return (
          fromMs: _utcMs(DateTime(today.year, today.month, 1)),
          toMs: _utcMs(DateTime(today.year, today.month + 1, 1)),
        );
      case ImportDatePreset.custom:
        if (start == null || end == null || !isValid) {
          return (fromMs: null, toMs: null);
        }
        final DateTime s = dayOf(start!);
        final DateTime e = dayOf(end!);
        // End is inclusive: exclusive upper bound is the next local day.
        return (
          fromMs: _utcMs(s),
          toMs: _utcMs(DateTime(e.year, e.month, e.day + 1)),
        );
    }
  }

  String label() {
    switch (preset) {
      case ImportDatePreset.allTime:
        return 'Date';
      case ImportDatePreset.today:
        return 'Today';
      case ImportDatePreset.last7Days:
        return 'Last 7 days';
      case ImportDatePreset.thisMonth:
        return 'This month';
      case ImportDatePreset.custom:
        String two(int v) => v.toString().padLeft(2, '0');
        String fmt(DateTime? d) => d == null
            ? '?'
            : '${d.year}-${two(d.month)}-${two(d.day)}';
        return '${fmt(start)} – ${fmt(end)}';
    }
  }

  @override
  bool operator ==(Object other) {
    if (other is! ImportDateFilter) return false;
    if (other.preset != preset) return false;
    if (preset != ImportDatePreset.custom) return true;
    return dayOf(other.start!) == dayOf(start!) &&
        dayOf(other.end!) == dayOf(end!);
  }

  @override
  int get hashCode => preset != ImportDatePreset.custom
      ? Object.hash(preset, null, null)
      : Object.hash(preset, dayOf(start!), dayOf(end!));
}
