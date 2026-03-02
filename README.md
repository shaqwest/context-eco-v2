<p align="center">
  <img src="logo.png" width="120" alt="Context logo" />
</p>

<h1 align="center">Context</h1>

<p align="center">
  <strong>Save links. Organise everything. Never lose context again.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart" alt="Dart" />
  <img src="https://img.shields.io/badge/Firebase-Backend-FFCA28?logo=firebase" alt="Firebase" />
  <img src="https://img.shields.io/badge/Material_3-Design-6C63FF" alt="Material 3" />
</p>

---

## What is Context?

**Context** is a cross-platform link manager built with Flutter. It lets you save, tag, and organise links into colour-coded folders — from your phone, your browser, or anywhere you can share a URL.

It ships with a companion **Chrome Extension** that lets you save links straight from the browser into your Context account with one click.

---

## ✨ Features

| Area | Details |
|---|---|
| 🎬 **Onboarding** | 4-page swipable welcome flow with custom-painted animated illustrations, skip button, and page indicators |
| 🔐 **Authentication** | Google Sign-In via Firebase Auth (more providers coming soon) |
| 📂 **Folders** | Create, edit, delete, and colour-code folders with custom icons; supports nested subfolders |
| 📥 **Inbox** | Indestructible root folder that acts as the default receiver for shared links and extension imports |
| 🔗 **Links** | Save, edit, tag, and organise links with auto-fetched metadata (title, image, domain) |
| 📝 **Notes** | Per-folder notes with JIRA-style priority levels (P0–P4), tags, auto-save on exit, and read/edit mode toggle |
| 🗂️ **Tabbed Folder View** | Folder detail screen splits into "Folders" and "Notes" tabs with swipeable navigation |
| 🎨 **Adaptive Colours** | Priority badges use theme-aware colours that stay readable in both light and dark mode |
| 👆 **Swipe Actions** | Swipe-to-edit and swipe-to-delete on links and folders via `flutter_slidable` |
| 🔍 **Search** | Full-text search across all links, folders, and notes |
| 🕑 **Recent Activity** | Dedicated tab showing recently added/updated items (excludes soft-deleted items) |
| 🗑️ **Trash** | Soft-delete with restore — nothing is lost by accident |
| 📤 **Share Intent** | Share a URL from any app on Android/iOS and it lands in Context |
| 📦 **Bulk Import** | Select and import multiple URLs at once into your Inbox |
| 🌗 **Theming** | System / Light / Dark mode with Material 3 dynamic colour |
| 🧩 **Chrome Extension** | Manifest V3 extension to save the active tab directly to Firestore |
| 📜 **Privacy Policy** | Built-in privacy policy screen |

---

## 🏗️ Architecture

```
lib/
├── main.dart                  # App entry-point, GoRouter setup
├── firebase_options.dart      # FlutterFire configuration
├── core/
│   ├── router/                # Shared routing helpers
│   ├── services/              # App-wide services
│   ├── theme/                 # ThemeMode controller (Riverpod)
│   └── utils/                 # General utilities
└── features/
    ├── auth/                  # Google Sign-In (Firebase Auth)
    │   ├── data/              # AuthRepository
    │   └── presentation/      # LoginScreen (onboarding + sign-in)
    ├── dashboard/             # Main hub
    │   ├── data/              # DashboardRepository (Firestore)
    │   ├── domain/            # FolderModel, LinkModel (Freezed)
    │   └── presentation/      # DashboardScreen, FolderDetailScreen,
    │                          # RecentScreen, SearchScreen, TrashScreen
    ├── notes/                 # Notes system
    │   ├── domain/            # NoteModel, NotePriority enum
    │   └── presentation/      # NoteEditorScreen (read/edit modes)
    ├── links/                 # Link-specific logic
    ├── settings/              # SettingsScreen, PrivacyPolicyScreen
    └── share/                 # BulkImportScreen (share intent)
```

The codebase follows **feature-first** organisation with a lightweight **data → domain → presentation** layering inside each feature.

### Key Libraries

| Library | Role |
|---|---|
| `flutter_riverpod` + `riverpod_annotation` | State management & dependency injection |
| `freezed` + `json_serializable` | Immutable models with code generation |
| `go_router` | Declarative routing with auth-guard redirects |
| `cloud_firestore` | Primary data store (per-user collections) |
| `firebase_auth` + `google_sign_in` | Authentication |
| `receive_sharing_intent` | Android/iOS share-intent receiver |
| `hive` / `hive_flutter` | Local cache (retained for offline support) |
| `google_fonts` | Typography |
| `flutter_staggered_animations` | List entrance animations |
| `flutter_slidable` | Swipe-to-edit / swipe-to-delete actions |
| `shared_preferences` | Lightweight local key-value storage |
| `url_launcher` | Open links in external browser |
| `flutter_colorpicker` | Folder colour selection |
| `timeago` | Human-readable relative timestamps |
| `http` + `html` | Link metadata scraping |

---

## 🧩 Chrome Extension

Located in `context_extension/`. A Manifest V3 Chrome extension that:

- Authenticates with the same Google account via Chrome Identity API
- Saves the current tab's URL directly to Firestore under the user's account
- Provides a popup UI for quick link saving with folder selection

**Load unpacked** in `chrome://extensions` → select the `context_extension/` folder.

---

## 🚀 Getting Started

### Prerequisites

- **Flutter SDK** ≥ 3.0.0
- **Firebase project** with Auth + Firestore enabled
- **FlutterFire CLI** (or manually configured `firebase_options.dart`)

### Setup

```bash
# 1. Clone the repo
git clone https://github.com/<your-username>/context_app_v2.git
cd context_app_v2

# 2. Install dependencies
flutter pub get

# 3. Generate code (Freezed, Riverpod, JSON, Hive adapters)
dart run build_runner build --delete-conflicting-outputs

# 4. Run the app
flutter run
```

### Firebase Configuration

Make sure your Firebase project has:

1. **Authentication** → Google sign-in provider enabled
2. **Cloud Firestore** → Database created (start in test mode for dev)
3. Platform-specific config files in place (`google-services.json` for Android, `GoogleService-Info.plist` for iOS)

---

## 📁 Data Model

### Firestore Structure

```
users/{userId}/
  ├── v2_folders/{folderId}   → FolderModel
  ├── v2_links/{linkId}       → LinkModel
  └── v2_notes/{noteId}       → NoteModel
```

### FolderModel

| Field | Type | Description |
|---|---|---|
| `id` | `String` | Document ID (`inbox` for the Inbox folder) |
| `title` | `String` | Display name |
| `parentFolderId` | `String?` | Parent folder (null = root level) |
| `iconCodePoint` | `int` | Material icon code point |
| `color` | `int` | ARGB colour value |
| `itemsCount` | `int` | Cached link count |
| `tags` | `List<String>` | Folder-level tags |
| `createdAt` / `updatedAt` | `DateTime` | Timestamps |
| `deletedAt` | `DateTime?` | Soft-delete marker |

### LinkModel

| Field | Type | Description |
|---|---|---|
| `id` | `String` | Document ID |
| `title` | `String` | Link title (auto-fetched or manual) |
| `url` | `String` | Full URL |
| `folderId` | `String` | Parent folder reference |
| `tags` | `List<String>` | User-defined tags |
| `description` | `String` | Notes / description |
| `imageUrl` | `String?` | OG image / favicon |
| `domain` | `String?` | Extracted domain |
| `createdAt` / `updatedAt` | `DateTime` | Timestamps |
| `deletedAt` | `DateTime?` | Soft-delete marker |

### NoteModel

| Field | Type | Description |
|---|---|---|
| `id` | `String` | Document ID |
| `title` | `String` | Note title |
| `content` | `String` | Note body (plain text) |
| `folderId` | `String` | Parent folder reference |
| `tags` | `List<String>` | User-defined tags (auto-seeded with folder name) |
| `priority` | `int` | JIRA-style priority: 0 = Blocker, 1 = High, 2 = Major, 3 = Minor, 4 = Trivial |
| `createdAt` / `updatedAt` | `DateTime` | Timestamps |
| `deletedAt` | `DateTime?` | Soft-delete marker |

> **Firestore indexes required:** `v2_notes` needs a composite index on `deletedAt` (Ascending) + `updatedAt` (Descending) for the Recent Activity queries.

---

## 🎨 Theming

Context uses **Material 3** with a seed colour of `#6C63FF`. The app supports three modes controlled by a Riverpod `StateProvider`:

- **System** — follows OS preference
- **Light** — bright background (`#F8F9FE`)
- **Dark** — dark background (`#121212`)

---

## ⚡ Performance

- **120 Hz support** — high-resolution touch sampling is enabled (`GestureBinding.resamplingEnabled`)
- **Portrait lock** — prevents layout reflow on orientation changes
- **Staggered animations** — play once on initial load, skipped on rebuilds to avoid jank
- **Responsive layout** — spacing and header sizes scale with screen dimensions for consistent UX across phone form-factors
- **Sliding tab transitions** — bottom navigation uses `PageView` for smooth swipe transitions between tabs

---

## 📄 License

This project is private and not published to pub.dev.
