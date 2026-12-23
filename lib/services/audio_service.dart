import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _mutedKey = 'audio_muted';

/// Which looping background track should currently be playing.
enum BackgroundTrack { flute, writing }

/// The three result tiers a Check (or Free Draw guess) can land in — see
/// [AudioService.playResult].
enum ResultSound { success, close, fail }

/// Looping background music (a Chittagong Hill Tracts–style flute on
/// Welcome/Home, a lighter tune while actually drawing) plus one-shot
/// result sound effects, with a single mute switch for both.
///
/// Mirrors [ReminderService]'s shape: a static service backed by
/// shared_preferences for the one piece of state that must persist (mute).
/// Playback failures (most commonly: the audio file hasn't been added yet)
/// are swallowed rather than thrown, the same way [LetterRecognizer] turns a
/// missing model into a message instead of a crash — background music is
/// decoration, never something that should be able to break the app.
class AudioService {
  AudioService._();

  static final _musicPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.loop);
  static final _sfxPlayer = AudioPlayer()..setReleaseMode(ReleaseMode.release);
  static bool _muted = false;
  static bool _initialized = false;
  static BackgroundTrack? _currentTrack;

  /// Loads the saved mute preference. Call once, early in main().
  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    _muted = prefs.getBool(_mutedKey) ?? false;
    await _musicPlayer.setVolume(0.45);
  }

  static bool get isMuted => _muted;

  static Future<void> setMuted(bool muted) async {
    _muted = muted;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_mutedKey, muted);
    if (muted) {
      await _tryCall(_musicPlayer.stop);
    } else if (_currentTrack != null) {
      await _tryCall(() => _musicPlayer.play(AssetSource(_asset(_currentTrack!))));
    }
  }

  /// Starts looping [track]; a no-op if it's already the one playing, so
  /// screens can call this on every initState without causing a restart
  /// (e.g. Home and Welcome both want the flute — navigating between them
  /// shouldn't retrigger it).
  static Future<void> playBackground(BackgroundTrack track) async {
    if (_currentTrack == track) return;
    _currentTrack = track;
    await _tryCall(_musicPlayer.stop);
    if (_muted) return;
    await _tryCall(() => _musicPlayer.play(AssetSource(_asset(track))));
  }

  static Future<void> stopBackground() async {
    _currentTrack = null;
    await _tryCall(_musicPlayer.stop);
  }

  static Future<void> playResult(ResultSound sound) async {
    if (_muted) return;
    await _tryCall(_sfxPlayer.stop);
    await _tryCall(() => _sfxPlayer.play(AssetSource(_sfxAsset(sound))));
  }

  static String _asset(BackgroundTrack track) {
    switch (track) {
      case BackgroundTrack.flute:
        return 'audio/flute_loop.mp3';
      case BackgroundTrack.writing:
        return 'audio/writing_tune.mp3';
    }
  }

  static String _sfxAsset(ResultSound sound) {
    switch (sound) {
      case ResultSound.success:
        return 'audio/result_success.mp3';
      case ResultSound.close:
        return 'audio/result_close.mp3';
      case ResultSound.fail:
        return 'audio/result_fail.mp3';
    }
  }

  static Future<void> _tryCall(Future<void> Function() call) async {
    try {
      await call();
    } catch (_) {
      // Missing/corrupt audio file, no audio output device, etc. — audio is
      // decoration, so a failure here must never surface to the user.
    }
  }
}
