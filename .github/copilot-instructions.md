# AI Coding Guidelines for context_app
# PROJECT RULES: CONTEXT APP (V2)

## 1. PROJECT IDENTITY
**Name:** Context App
**Goal:** A high-volume link organizer and knowledge management system.
**Core Vibe:** "Command Center" aesthetic (Dark mode, animations, efficient).

## 2. TECH STACK (STRICT)
We are rebuilding on the **Erengun/Flutter-Riverpod-Template** standards.

### Core Framework
- **Language:** Dart 3.x (Strict Typing).
- **Framework:** Flutter (Latest Stable).
- **Architecture:** Feature-First (e.g., `lib/features/dashboard/`, `lib/features/auth/`).

### The Brain (State & Logic)
- **Management:** `flutter_riverpod` with `riverpod_generator`.
  - *Rule:* Use `@riverpod` annotations for everything. No manual providers.
  - *Rule:* NEVER use `setState`. UI only listens to changes.
- **Data Models:** `freezed` & `json_serializable`.
  - *Rule:* All data models must be immutable Freezed classes.

### The Body (Navigation & UI)
- **Routing:** `go_router` with Typed Routes.
- **UI System:** Material 3.
- **Animation:** `flutter_staggered_animations` (Required for lists/grids).
- **Icons:** Cupertino Icons or Material Icons.

### The Spine (Backend & Data)
- **Strategy:** "Mock First, Firebase Later".
- **Database:** Cloud Firestore (Eventually).
- **Local Cache:** Hive CE.
- **Auth:** Firebase Auth (Google Sign-In).

## 3. CODING WORKFLOW
When I ask for a feature, follow this strict order:
1.  **Domain:** Define the Model (Freezed) first.
2.  **Data:** Create the Repository (Mock or Real).
3.  **Presentation:** Create the Controller (AsyncNotifier).
4.  **UI:** Build the Screen (StatelessWidget + Consumer).

## 4. BEST PRACTICES
- **Async Safety:** Always handle `loading`, `error`, and `data` states in the UI.
- **Imports:** Use relative imports for files within the same feature, absolute imports for shared core files.
- **Security:** Never hardcode secrets. Use `.env`.