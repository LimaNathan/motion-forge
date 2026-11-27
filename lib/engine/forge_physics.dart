import 'dart:math' as math;

/// Deterministic Mulberry32 PRNG for reproducible grain, glitch, and scramble effects.
class ForgePrng {
  ForgePrng(int seed) : _state = seed & 0xFFFFFFFF;

  int _state;

  /// Returns the next unsigned 32-bit integer in `[0, 0xFFFFFFFF]`.
  int nextUint32() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = _imul32(t ^ (t >> 15), t | 1);
    t ^= (t + _imul32(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF;
    return (t ^ (t >> 14)) & 0xFFFFFFFF;
  }

  /// Returns a deterministic double in `[0.0, 1.0)`.
  double nextDouble() => nextUint32() / 4294967296.0;

  /// Returns a deterministic integer in `[0, max)`.
  int nextInt(int max) {
    if (max <= 0) return 0;
    return nextUint32() % max;
  }

  /// Returns a deterministic double in `[min, max)`.
  double nextRange(double min, double max) => min + (max - min) * nextDouble();

  /// Returns `true` with probability [probability].
  bool nextBool([double probability = 0.5]) => nextDouble() < probability;

  /// Creates an independent child PRNG derived from the current state and [salt].
  ForgePrng fork(int salt) => ForgePrng(nextUint32() ^ salt);

  static int _imul32(int a, int b) {
    final aHi = (a >> 16) & 0xFFFF;
    final aLo = a & 0xFFFF;
    final bHi = (b >> 16) & 0xFFFF;
    final bLo = b & 0xFFFF;
    final low = aLo * bLo;
    final mid = ((aHi * bLo + aLo * bHi) & 0xFFFF) << 16;
    return (low + mid) & 0xFFFFFFFF;
  }
}

/// Clamps [value] to `[0.0, 1.0]`.
double clamp01(double value) {
  if (value <= 0.0) return 0.0;
  if (value >= 1.0) return 1.0;
  return value;
}

/// Linearly interpolates between [a] and [b] by [t].
double lerpNum(double a, double b, double t) => a + (b - a) * t;

/// Inverse linear interpolation returning where [value] sits between [a] and [b].
double invLerp(double a, double b, double value) {
  if (a == b) return 0.0;
  return (value - a) / (b - a);
}

/// Remaps [value] from `[inMin, inMax]` to `[outMin, outMax]`.
double remap(
  double value,
  double inMin,
  double inMax,
  double outMin,
  double outMax, {
  bool clamp = true,
}) {
  var u = invLerp(inMin, inMax, value);
  if (clamp) u = clamp01(u);
  return lerpNum(outMin, outMax, u);
}

/// Normalized sub-progress in `[0.0, 1.0]` for the window `[start, end]`.
double subProgress(double t, double start, double end) {
  if (end <= start) return t >= end ? 1.0 : 0.0;
  return clamp01((t - start) / (end - start));
}

/// Cubic ease-out curve.
double easeOutCubic(double t) {
  final u = clamp01(t);
  final inv = 1.0 - u;
  return 1.0 - inv * inv * inv;
}

/// Quartic ease-in-out curve.
double easeInOutQuart(double t) {
  final u = clamp01(t);
  if (u < 0.5) return 8.0 * u * u * u * u;
  final inv = -2.0 * u + 2.0;
  return 1.0 - (inv * inv * inv * inv) / 2.0;
}

/// Exponential ease-out curve.
double easeOutExpo(double t) {
  final u = clamp01(t);
  if (u >= 1.0) return 1.0;
  return 1.0 - math.pow(2.0, -10.0 * u).toDouble();
}

/// Analytic damped harmonic spring stepping from `0.0` at `t <= 0` toward `1.0`.
///
/// [t] is elapsed time in seconds. Default parameters produce a snappy
/// technical settle with minimal controlled overshoot.
double spring(
  double t, {
  double stiffness = 260,
  double damping = 24,
  double mass = 1,
}) {
  if (t <= 0.0) return 0.0;
  final m = mass <= 0.0 ? 1.0 : mass;
  final k = stiffness <= 0.0 ? 1.0 : stiffness;
  final c = damping < 0.0 ? 0.0 : damping;

  final omega0 = math.sqrt(k / m);
  final zeta = c / (2.0 * math.sqrt(k * m));

  if (zeta < 0.999) {
    final omegaD = omega0 * math.sqrt(1.0 - zeta * zeta);
    final decay = math.exp(-zeta * omega0 * t);
    final sinTerm = (zeta * omega0 / omegaD) * math.sin(omegaD * t);
    final cosTerm = math.cos(omegaD * t);
    return 1.0 - decay * (cosTerm + sinTerm);
  }
  if (zeta <= 1.001) {
    final decay = math.exp(-omega0 * t);
    return 1.0 - decay * (1.0 + omega0 * t);
  }
  final s = math.sqrt(zeta * zeta - 1.0);
  final r1 = -omega0 * (zeta - s);
  final r2 = -omega0 * (zeta + s);
  final c2 = r1 / (r1 - r2);
  final c1 = 1.0 - c2;
  return 1.0 - (c1 * math.exp(r1 * t) + c2 * math.exp(r2 * t));
}

/// Normalized damped settle curve over [duration] seconds with controlled [overshoot].
///
/// Returns `0.0` for `t <= 0` and converges cleanly to `1.0` at `t >= duration`.
double dampedSettle(
  double t, {
  double duration = 0.55,
  double overshoot = 0.08,
}) {
  if (t <= 0.0) return 0.0;
  if (duration <= 0.0 || t >= duration) return 1.0;

  final u = clamp01(t / duration);
  // Smooth decay envelope reaching exactly 0 at u == 1.
  final envelope = math.pow(1.0 - u, 2.2).toDouble();
  final wave = math.sin(u * math.pi * 1.45);
  final base = easeOutCubic(u);
  return base + overshoot * 1.35 * wave * envelope;
}

/// Staggered cascade progress for item [index] at local elapsed time [localT].
double staggerCascade(
  int index,
  double localT, {
  double step = 0.08,
  double duration = 0.45,
}) {
  final start = index * step;
  if (localT <= start) return 0.0;
  return dampedSettle(localT - start, duration: duration, overshoot: 0.06);
}
