import 'dart:math';

/// Découpe le temps réel, irrégulier, en pas de simulation de durée constante.
///
/// Le temps qui ne remplit pas un pas entier est conservé pour l'image
/// suivante ; [alpha] indique où se situe le rendu entre les deux derniers pas.
final class FixedStepClock {
    FixedStepClock({required this.stepDuration, required this.maxFrameTime});

    final double stepDuration;

    /// Plafond par image, pour ne pas simuler d'un coup une longue interruption.
    final double maxFrameTime;

    double _accumulator = 0;

    double get alpha => (_accumulator / stepDuration).clamp(0.0, 1.0);

    void add(double elapsedSeconds) {
        _accumulator += min(max(elapsedSeconds, 0.0), maxFrameTime);
    }

    /// Retire un pas du temps accumulé ; `false` quand il n'en reste plus.
    bool consumeStep() {
        if (_accumulator < stepDuration) {
            return false;
        }
        _accumulator -= stepDuration;
        return true;
    }
}
