/// The least and the most a daily study time can be, and what it counts in,
/// all in minutes.
const studyTimeLeast = 10;
const studyTimeMost = 24 * 60;
const _studyTimeUnit = 5;

/// Where − and + stand: every 5 minutes up to an hour, every 30 up to three
/// and every hour past it. A time between two of them is typed.
final _stops = [
  for (var at = studyTimeLeast; at < 60; at += _studyTimeUnit) at,
  for (var at = 60; at < 180; at += 30) at,
  for (var at = 180; at <= studyTimeMost; at += 60) at,
];

/// The stop after [minutes], or before it with [forward] false; null where
/// there is none.
int? studyTimeStep(int minutes, {required bool forward}) {
  for (final stop in forward ? _stops : _stops.reversed) {
    if (forward ? stop > minutes : stop < minutes) return stop;
  }
  return null;
}

/// The time nearest [minutes] that can be picked.
int nearestStudyTime(int minutes) =>
    ((minutes / _studyTimeUnit).round() * _studyTimeUnit).clamp(
      studyTimeLeast,
      studyTimeMost,
    );
