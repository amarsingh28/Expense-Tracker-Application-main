## Quick orientation for AI coding agents

This repo is a small Flutter app implemented primarily in a single file. Apply edits conservatively and prefer minimal, targeted changes.

- **Big picture:** a single-file Flutter prototype. Key UI flows live in `lib/main.dart`: onboarding (`SignupPage` → `IncomeSetupPage`) then the main app `HomeTabs` which holds in-memory state (expenses, subscriptions, budgets). There is no persistent storage or backend.

- **Major components (where to look):**
  - App entry / routing: `lib/main.dart` (root of app)
  - Models: `Expense`, `Subscription` are plain Dart classes inside `lib/main.dart`
  - Main UI: `HomeTabs` stateful widget holds lists and budget Map and exposes `addExpense`, `deleteExpense`, `addSubscription`, `updateBudget`
  - Charts: uses `fl_chart` for pie charts (see `pubspec.yaml` dependency and `PieChart` usage in `lib/main.dart`)

- **Why the structure:** the app is a demo/prototype with UI, state and models co-located for simplicity. Large refactors should extract providers/services and add persistence (SQLite / shared_preferences) rather than scatter edits across unrelated Widgets.

- **Project-specific conventions & notable patterns:**
  - UI logic and state live in StatefulWidgets rather than using the `provider` package (the `provider` dependency exists in `pubspec.yaml` but is not currently used). Consider migrating state to providers only as a single, focused change.
  - Modal editing flows use `showModalBottomSheet` for add/edit of expenses and subscriptions.
  - Notifications use `ScaffoldMessenger.of(context).showSnackBar(...)` for success/undo actions.
  - Category metadata (icons/colors) is defined as local switch helpers: `getCategoryColor` / `getCategoryIcon` in `lib/main.dart` — update both when adding new categories.

- **Build / run / test commands (what actually works):**
  - Fetch deps: `flutter pub get`
  - Run on connected device/emulator: `flutter run` (hot reload supported)
  - Build APK: `flutter build apk --release`
  - Run tests (no tests currently): `flutter test`

- **Dependencies to watch:**
  - `fl_chart` — used for analytics pie chart in `lib/main.dart`.
  - `intl` — used for `DateFormat`.
  - `provider` — present in `pubspec.yaml` but unused; avoid adding provider-based code without updating `pubspec.yaml` and refactoring state into providers.

- **Safe change guidance:**
  - Small UI tweaks: edit `lib/main.dart` and maintain existing widget tree shape to avoid breaking navigation.
  - Introducing persistence: add a `services/` or `lib/data/` folder, implement a storage service, then replace in-memory lists in `HomeTabs` with a provider that reads/writes via the service.
  - Adding tests: create `test/` unit tests around pure model logic and helper functions (e.g., budget calculations, category totals). Avoid snapshotting large UI until refactor.

- **Examples (where to change for common tasks):**
  - Add new category: update `categories` list in `IncomeSetupPage` and `HomeTabs`, then update `getCategoryColor` / `getCategoryIcon` helpers.
  - Persist expenses: create a `lib/services/storage.dart`, implement `saveExpense`/`loadExpenses`, and swap `expenses` list in `HomeTabs` to load from the service during `initState()`.

- **Files to open first:**
  - [lib/main.dart](lib/main.dart) — main implementation (UI + models)
  - [pubspec.yaml](pubspec.yaml) — dependencies and assets
  - [README.md](README.md) — project description (minimal)

If any section is unclear or you want more detail (e.g., a suggested refactor plan to extract state to `provider`), tell me which part to expand and I will iterate.
