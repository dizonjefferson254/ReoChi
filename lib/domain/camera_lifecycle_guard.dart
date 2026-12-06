/// Tracks whether a camera initialization attempt is still valid.
///
/// Each transition between resumed and non-resumed advances [generation].
/// An asynchronous camera operation must re-check its captured generation
/// after every awaited platform call before starting or publishing the camera.
class CameraLifecycleGuard {
  bool _isResumed = true;
  bool _isDisposed = false;
  int _generation = 0;

  bool get isResumed => _isResumed && !_isDisposed;
  bool get isDisposed => _isDisposed;
  int get generation => _generation;

  bool isCurrent(int generation) =>
      !_isDisposed && _isResumed && generation == _generation;

  void setResumed(bool resumed) {
    if (_isDisposed || _isResumed == resumed) return;
    _isResumed = resumed;
    _generation++;
  }

  /// Permanently invalidates pending work when the owning screen is disposed.
  /// Later lifecycle notifications cannot make this guard active again.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _isResumed = false;
    _generation++;
  }
}
