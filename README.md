# SaveSense

**An offline Android app that finds the gentlest way to reach your savings goal, and learns what suits you month by month.**

No internet permission. No server. No account. Your spending never leaves your phone.

## How it works

You enter what you spent each month per category, and a monthly savings goal. SaveSense then:

1. **Finds a plan by gradient descent.** For every category it chooses a cut `u` (0 = no change, 0.3 = spend 30% less) that minimises

   ```
   loss = W * relu(1 - total_cut / needed)^2          # still short of the goal?
        + sum over categories of u^2 * (usual / needed) / flexibility
                                                       # how much changing this habit hurts you
   ```

   The gradients come from a tiny autograd engine (`lib/engine.dart`): every number remembers how it was computed, and `backward()` applies the chain rule. Big, flexible categories get cut most; fixed ones (rent, EMI) are never touched.

2. **Learns from you.** Edit a suggestion, or spend differently from the plan, and SaveSense takes one gradient step on that category's *flexibility*. Next month's plan fits you better. The **Learned** tab shows every change.

3. **Starts from your lifestyle**: Balanced, Foodie, Traveller, Family first or Super saver.

## Code

| File | What it is |
|---|---|
| `lib/engine.dart` | autograd engine: `Value`, `+`, `*`, `relu`, `backward()` |
| `lib/planner.dart` | the loss, gradient descent (`makePlan`) and learning (`learn`) |
| `lib/store.dart` | data model, saved only on the phone |
| `lib/screens/` | Months, Plan, Learned, Settings |
| `brain/` | the same engine and planner in Python, with tests (`python brain/test_planner.py`) |
| `test/planner_test.dart` | the same checks in Dart (`flutter test`) |

## Build the APK

Needs the Flutter SDK and Android Studio (Android SDK).

```
flutter create --org com.wishapples --project-name savesense savesense
```

Copy this repo's `lib/`, `test/` and `pubspec.yaml` over the generated ones (delete the generated `test/widget_test.dart`), then:

```
flutter pub get
flutter test
flutter build apk --release
```

The APK is in `build/app/outputs/flutter-apk/app-release.apk`.

**Privacy check:** don't add `android.permission.INTERNET` to `android/app/src/main/AndroidManifest.xml`. Flutter only adds it to the debug build, so the release APK cannot reach the internet. On the phone: *App info → Permissions* shows no permissions.

## Status

Version 1.0, a learning project built in the open. Feedback and issues welcome.

*A demo of gradient descent and adaptive learning, not financial advice.*

## License

MIT
