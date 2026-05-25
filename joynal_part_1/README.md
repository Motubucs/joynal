# JOYNAL: Project Technical Documentation

JOYNAL is a cross-platform Flutter application designed as a personal productivity and expression hub. It combines task management, calendar scheduling, and a powerful freestyle journaling module.

## 🚀 Project Architecture
The project follows a **Modified MVC (Model-View-Controller)** pattern for clean separation of concerns:
- **Models**: Define the data structures.
- **Views**: UI components and pages.
- **Controllers**: Handle business logic and data flow between views and services.
- **Services**: Direct interfaces with external APIs (Firebase Auth, Firestore, Storage).

---

## 📁 Core Directory Structure

### `lib/models/`
- **`user_model.dart`**: Stores user profile info, including custom accent colors and bio.
- **`event_model.dart`**: Structure for tasks and calendar events.
- **`journal_model.dart`**: The top-level container for a journal entry.
- **`journal_element.dart`**: Defines the "building blocks" of the journal canvas (Text, Image, Drawing).

### `lib/controllers/`
- **`auth_wrapper.dart`**: Gatekeeper that redirects to Login or Dashboard depending on auth state.
- **`calendar_controller.dart`**: Handles Firestore CRUD for events.
- **`journal_controller.dart`**: Manages journal entry creation, saving, and media uploads.
- **`profile_controller.dart`**: Handles user profile updates and picture uploads.

### `lib/services/`
- **`auth_service.dart`**: Main entry point for Firebase Auth (Google & Email).
- **`admin_service.dart`**: Functions for administrative roles, banning, and analytics.

---

## 🧠 Technical Deep Dive: Key Modules

### 1. Authentication & Security (`AuthService.dart` & `AuthWrapper.dart`)
- **State Persistence**: The `AuthWrapper` uses a `StreamBuilder` that listens to `FirebaseAuth.instance.authStateChanges()`. This ensures that even after a hard restart, the app correctly remembers if a user is logged in.
- **Firestore Synchronization**: Upon registration in `AuthService`, a new document is automatically created in the `users` collection using the Firebase UID, initializing the user's `accentColorHex` and personal bio.

### 2. Freestyle Journal Engine (`journal_canvas_page.dart`)
The canvas engine uses a hybrid approach of **Flutter Stack** and **Custom Painting**:

#### A. The Painting Layer (`_StrokePainter`)
- **Performance**: High-frequency path updates are handled via `setState` with optimized `CustomPaint` repaints.
- **Line Textures**: To achieve dashed and dotted lines, we use `path.computeMetrics()`. 
    - *Dashed*: Iterates through path segments and draws lines for the "on" portions.
    - *Dotted*: Places circular dots at fixed intervals along the path curve.
- **Eraser Logic**: The `_eraserRemoveStrokes` method calculates the distance between the touch point and every point in every `DrawnStroke`. If a point is within the eraser radius, the entire stroke is removed.

#### B. Component Layer (Text & Image)
- **Transformations**: Every `JournalElement` is wrapped in a `Transform.rotate` widget.
- **Gestures**: `GestureDetector` handles three distinct behaviors:
    - *Drag*: Updates the `x` and `y` coordinates.
    - *Resize*: A specific handle at the bottom-right calculates the delta and updates `width`/`height`.
    - *Rotate*: A top-right handle uses `math.atan2` between the handle position and the element center to determine the rotation angle.

### 3. Data Persistence & JSON Mapping (`JournalElement.dart`)
Persisting a complex canvas with thousands of points requires efficient mapping:
- **Serialization**: The `JournalElement` model converts nested types (like Stroke lists) into JSON strings stored within a single Firestore field.
- **Polymorphism**: The `type` enum (`text`, `image`, `drawing`) tells the `JournalCanvasPage` exactly how to render each element when the journal is loaded from the database.

### 4. Task Management & Dashboard (`dashboard_page.dart`)
- **Task Filtering**: The dashboard splits events into "Upcoming" and "Done" on the fly.
- **Interactive Animation**: The `InteractiveTaskItem` uses a combination of `AnimatedOpacity` and `AnimatedPositioned` to provide a satisfying "slide out" feel when a task is checked off.

### 5. Profile & Personalization (`profile_page.dart`)
- **Dynamic Theming**: The app's primary color is not hardcoded. It is pulled from `UserModel.accentColorHex`. When a user changes their accent color, the entire UI theme updates in real-time across the app.
- **Media Management**: `ProfileController.uploadProfilePicture()` handles the heavy lifting of sending files to Firebase Storage and updating the resulting URL in Firestore.

---

## 🛠 Tech Stack
- **Frontend**: Flutter (Dart)
- **Database**: Cloud Firestore (NoSQL)
- **Authentication**: Firebase Auth (Google & Email)
- **Storage**: Firebase Storage (for profile pics and journal media)
- **State Management**: Streams and `setState` for high-performance canvas updates.

---

## 🎨 Design System
- **Colors**: Premium gradient system (#8c52ff to #5ce1e6).
- **Typography**: Modern sans-serif fonts (Roboto, Lato) combined with serif display fonts (Playfair Display) for an elegant look.
- **Icons**: Clean, minimalist Vector icons to maintain a professional aesthetic.

## 🛑 Developer Notes
- **Composite Indexes**: Compound queries (like filtering by both `userID` and `date`) should be handled with care. The app current uses client-side filtering for journals to avoid complex index management while maintaining flexibility.
- **Performance**: Heavy canvas drawings are stored as point arrays; for very large journals, consider implementing path simplification to reduce Firestore document size.
