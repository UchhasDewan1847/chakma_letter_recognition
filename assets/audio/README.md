# Background music & sound effects

Read by `lib/services/audio_service.dart`. All playback failures (including
a missing file) are swallowed silently — audio is decoration, so the app
must keep working with any of these absent.

- `flute_loop.mp3` — ambient background loop for the Welcome and Home
  screens (a Chittagong Hill Tracts–style flute). **Not yet added** — to be
  supplied by the user; until then this one fails silently and plays nothing.
- `writing_tune.mp3` — loops instead of the flute while on the Practice or
  Free Draw screen. Source: Mixkit stock music, "Happy and All That"
  (https://assets.mixkit.co/music/514/514.mp3). Mixkit License — free for
  commercial use, no attribution required.
- `result_success.mp3` — plays on a match (Practice) or a confident guess
  (Free Draw). Source: Mixkit SFX, "Correct answer tone"
  (https://assets.mixkit.co/active_storage/sfx/2870/2870-preview.mp3).
- `result_close.mp3` — plays on a near-miss ("So close!") or an unsure guess.
  Source: Mixkit SFX, "Confirmation tone"
  (https://assets.mixkit.co/active_storage/sfx/2867/2867-preview.mp3).
- `result_fail.mp3` — plays on an outright miss or a low-confidence guess;
  deliberately a soft, non-punishing cue, not a harsh buzzer, since this is
  a kids' learning app. Source: Mixkit SFX, "Musical game over"
  (https://assets.mixkit.co/active_storage/sfx/959/959-preview.mp3).

All three Mixkit SFX and the music track are under the Mixkit License
(free for commercial use, no attribution required, per mixkit.co's stated
terms as of 2026-12-23) — downloaded directly from Mixkit's asset CDN.
