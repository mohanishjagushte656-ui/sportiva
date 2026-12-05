# Sportiva

A sports performance coach, not a fitness tracker. Pick the event you compete
in, set a target, and Sportiva:

- **analyses your form** from a short phone video, on the device
- **coaches you** with a briefing built from your data, plus an AI chat
- sets **daily goals** from a phased training plan
- charts your **progress** and estimates **when you will reach your goal**

Sports: athletics (100m, 200m, 400m, 800m, 1500m, 5000m, long jump), football,
cricket, basketball, tennis and swimming. Camera form analysis covers running,
the basketball shot, the tennis serve and the cricket bowling action; swimming
has no camera analysis.

## Screens

<p>
  <img src="docs/screenshots/today.png" width="190" alt="Today: current level, goal and estimated date">
  <img src="docs/screenshots/progress.png" width="190" alt="Progress chart with the projected date and likely window">
  <img src="docs/screenshots/form-report.png" width="190" alt="Form report: score, the fix that matters most, cue and drill">
  <img src="docs/screenshots/coach.png" width="190" alt="Coach briefing">
</p>

Shown with sample data. More in `docs/screenshots`.

## Run it

Open this folder in Android Studio and press Run, or from a terminal:

```
flutter pub get
flutter run
```

Use a real phone for form checks: the emulator's camera has nobody in it.

## AI coach

The chat runs on Claude. Add your own API key in the app under
Settings → AI coach. It is stored in the phone's secure keystore and sent only
to `api.anthropic.com`. Everything else works without a key.

Before publishing the app, move the Claude call behind your own server so no
key lives on users' phones.

## Layout

| Folder | What is in it |
| --- | --- |
| `lib/models` | Sports catalogue, athlete profile, results, form reports |
| `lib/logic` | Goal projection, training plan, pose maths, form analysis, coach briefing, Claude client |
| `lib/data` | The store: state held in memory and saved to the phone |
| `lib/screens` | Onboarding, the four tabs, camera capture, form report, settings |
| `lib/widgets` | Progress chart, score ring, pose overlay |
| `test` | Unit tests for the logic and widget tests for the main flows |

## Check it

```
flutter analyze
flutter test
```
