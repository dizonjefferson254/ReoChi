import 'package:cart_buddy/domain/camera_lifecycle_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts active and accepts its initial camera attempt', () {
    final guard = CameraLifecycleGuard();
    final generation = guard.generation;

    expect(guard.isResumed, isTrue);
    expect(guard.isCurrent(generation), isTrue);
  });

  test('invalidates an in-flight attempt when the app backgrounds', () {
    final guard = CameraLifecycleGuard();
    final attempt = guard.generation;

    guard.setResumed(false);

    expect(guard.isResumed, isFalse);
    expect(guard.isCurrent(attempt), isFalse);
  });

  test('a rapid pause and resume does not revive a stale attempt', () {
    final guard = CameraLifecycleGuard();
    final oldAttempt = guard.generation;

    guard.setResumed(false);
    guard.setResumed(true);

    expect(guard.isResumed, isTrue);
    expect(guard.isCurrent(oldAttempt), isFalse);
    expect(guard.isCurrent(guard.generation), isTrue);
  });

  test('duplicate lifecycle notifications do not advance generation', () {
    final guard = CameraLifecycleGuard();

    guard.setResumed(false);
    final pausedGeneration = guard.generation;
    guard.setResumed(false);

    expect(guard.generation, pausedGeneration);

    guard.setResumed(true);
    final resumedGeneration = guard.generation;
    guard.setResumed(true);

    expect(guard.generation, resumedGeneration);
  });

  test('disposing permanently invalidates pending camera work', () {
    final guard = CameraLifecycleGuard();
    final attempt = guard.generation;

    guard.dispose();

    expect(guard.isDisposed, isTrue);
    expect(guard.isResumed, isFalse);
    expect(guard.isCurrent(attempt), isFalse);

    guard.setResumed(true);
    expect(guard.isResumed, isFalse);
    expect(guard.isCurrent(guard.generation), isFalse);
  });

  test('disposing the lifecycle guard is idempotent', () {
    final guard = CameraLifecycleGuard();

    guard.dispose();
    final disposedGeneration = guard.generation;
    guard.dispose();

    expect(guard.generation, disposedGeneration);
    expect(guard.isDisposed, isTrue);
  });

  test('a stale attempt stays invalid after multiple lifecycle changes', () {
    final guard = CameraLifecycleGuard();
    final attempt = guard.generation;

    guard.setResumed(false);
    guard.setResumed(true);
    guard.setResumed(false);
    guard.setResumed(true);

    expect(guard.isCurrent(attempt), isFalse);
  });
}
