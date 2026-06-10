# JOY AI Assistant - Implementation Guide

## Overview

JOY is an AI-powered journaling assistant integrated into the JOYNAL journal app. It provides three key features:
1. **Summarize Journal** - Analyze and summarize journal entries
2. **Suggest Changes** - Get recommendations to improve journal entries
3. **Give me Ideas** - Generate creative prompts and productivity tips

## Architecture

```
┌─────────────────┐
│  Flutter App    │
│                 │
│ JOYAssistant    │
│ Widget          │
└────────┬────────┘
         │
         ▼
┌─────────────────────────────┐
│  AIService (Flutter)        │
│ - uploadScreenshot()        │
│ - getAIUsage()              │
│ - summarizeJournal()        │
│ - suggestJournalChanges()   │
│ - generateJournalIdeas()    │
└────────┬────────────────────┘
         │
         ▼
┌──────────────────────────┐
│ Firebase Cloud Functions │
│ (Node.js/TypeScript)     │
│                          │
│ - Gemini API calls       │
│ - Usage tracking         │
│ - Auth verification      │
└────────┬─────────────────┘
         │
         ▼
    ┌────────────────────┐
    │ Google Gemini API  │
    │ (gemini-1.5-flash) │
    └────────────────────┘
```

## Components

### 1. **JOYAssistantWidget** (`lib/widgets/joy_assistant_widget.dart`)
- Main floating button widget with pulsing animation
- Positioned at bottom-left of canvas (24px margin)
- Contains state management for:
  - Opening/closing popup
  - Loading state
  - Current response
  - Current action

**Key Properties:**
- Color: `0xFFFF6D2E` (Orange)
- Size: 64x64 px
- Animation: Pulsing glow effect (1500ms cycle)

### 2. **JOYPopup** (`lib/widgets/joy_popup.dart`)
- Dropdown panel showing three AI options
- Animated entrance (slide up + fade in, 400ms)
- Response display view (when AI response available)
- Features:
  - 3 action cards: Summarize, Suggest, Ideas
  - Copy to clipboard button
  - Close button
  - Scrollable response area

**Dimensions:**
- Width: 320px
- Dynamic height (max 350px with scrolling)

### 3. **JOYLoadingOverlay** (`lib/widgets/joy_overlay.dart`)
- Fullscreen loading overlay during AI processing
- Animated center indicator with:
  - Rotating circle
  - Pulsing center sphere
  - Shimmer effect
- Progress animation with 4 loading stages:
  1. "Capturing journal..."
  2. "Analyzing mood..."
  3. "Generating insights..."
  4. "Preparing JOY response..."
- Animated progress dots (shimmer animation)

### 4. **AIService** (`lib/services/ai_service.dart`)
- Singleton service handling all AI operations
- Methods:
  - `uploadScreenshot()` - Upload canvas screenshot to Firebase Storage
  - `getAIUsage()` - Retrieve user quota from Firestore
  - `summarizeJournal()` - Call Cloud Function
  - `suggestJournalChanges()` - Call Cloud Function
  - `generateJournalIdeas()` - Call Cloud Function

## Setup Instructions

### Step 1: Install Dependencies

Add these packages to `pubspec.yaml`:
```yaml
cloud_functions: ^6.1.0
firebase_storage: ^13.2.0
cloud_firestore: ^6.2.0
firebase_auth: ^6.3.0
```

Run: `flutter pub get`

### Step 2: Set Up Firebase Cloud Functions

#### 2a. Initialize Functions Directory
```bash
cd joynal_part_1
firebase init functions
# Select TypeScript
# Select your Firebase project
```

#### 2b. Update Functions Configuration

Copy the provided `functions/` directory structure:
```
functions/
├── package.json
├── tsconfig.json
└── src/
    └── index.ts
```

#### 2c. Install Dependencies
```bash
cd functions
npm install
```

#### 2d. Set Gemini API Key
```bash
firebase functions:config:set gemini.api_key="YOUR_GEMINI_API_KEY"
```

Get your API key from: https://aistudio.google.com/app/apikey

#### 2e. Deploy Functions
```bash
# From project root
firebase deploy --only functions
```

### Step 3: Configure Firestore Collections

#### 3a. Create `ai_usage` Collection
In Firebase Console → Firestore Database:

Create collection: `ai_usage`

Security rules:
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /ai_usage/{email} {
      allow read, write: if request.auth != null && request.auth.token.email == email;
    }
  }
}
```

#### 3b. Firebase Storage Rules
```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /ai_temp/{allPaths=**} {
      allow write: if request.auth != null && request.resource.size < 5 * 1024 * 1024;
      allow read: if false;
    }
  }
}
```

### Step 4: Screenshot Capture Integration

The JOY popup needs access to a screenshot of the current journal entry. This is handled via a callback function that will be implemented in `journal_canvas_page.dart`:

```dart
// In JOYPopup, implement screenshot capture:
final screenshotUrl = await _captureCanvasScreenshot();
```

The `RepaintBoundary` is already set up in the canvas rendering. To capture:
```dart
final RenderRepaintBoundary boundary = _canvasBoundaryKey.currentContext!
    .findRenderObject() as RenderRepaintBoundary;
final ui.Image image = await boundary.toImage();
final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
final Uint8List pngBytes = byteData!.buffer.asUint8List();

// Upload to Firebase Storage
final screenshotUrl = await AIService().uploadScreenshot(pngBytes, 'journal_screenshot.png');
```

## Usage Flow

1. **User taps JOY button** → Floating button opens popup with 3 options
2. **User selects action** → Loading overlay appears with animated progress
3. **Screenshot captured** → Canvas is converted to PNG and uploaded to Firebase Storage
4. **Cloud Function called** → Function receives screenshot URL and journal metadata
5. **Gemini API processes** → AI analyzes screenshot and responds
6. **Usage updated** → `ai_usage` document updated with request count and tokens
7. **Response displayed** → Popup shows response with copy/close options

## Quota Limits

Default quotas per user per month:
- **100 AI requests**
- **500,000 tokens**

Token estimates per request:
- Summarize: ~1,000 tokens
- Suggest Changes: ~1,200 tokens
- Generate Ideas: ~1,000 tokens

Modify in `functions/src/index.ts` → `checkAndUpdateUsage()` function

## Environment Variables

### Firebase Functions
```bash
GEMINI_API_KEY=your_api_key_here
```

Set via:
```bash
firebase functions:config:set gemini.api_key="YOUR_KEY"
```

Retrieve:
```bash
firebase functions:config:get
```

## Error Handling

### Common Errors

**"User must be authenticated"**
- Ensure user is logged in with Firebase Auth before using JOY
- Check: `FirebaseAuth.instance.currentUser != null`

**"Gemini API error"**
- Verify API key is set: `firebase functions:config:get`
- Check API is enabled in Google Cloud Project
- Verify API quota hasn't been exceeded

**"Monthly AI request limit reached"**
- User has reached 100 requests/month
- Quotas reset monthly on the 1st

**"Monthly token quota exhausted"**
- User has used 500,000 tokens/month
- Quotas reset monthly

### Debug Logging

Check Cloud Functions logs:
```bash
firebase functions:log
```

## Customization

### Change AI Model
Edit `functions/src/index.ts`:
```typescript
const model = genAI.getGenerativeModel({ model: 'gemini-2.0-flash' });
```

### Change Colors
Edit widget color values:
- **Floating button**: `0xFFFF6D2E`
- **Popup background**: Same orange with opacity variations
- **Loading overlay**: Orange gradient

### Change Quota Limits
Edit `functions/src/index.ts` → `checkAndUpdateUsage()`:
```typescript
if (monthlyCount >= 100) { // Change 100 to desired limit
  throw new functions.https.HttpsError('resource-exhausted', 'Monthly limit reached');
}
```

## Testing

### Local Testing with Emulator
```bash
firebase emulators:start --only functions
firebase deploy --only functions --force
```

### Manual Testing Checklist
- [ ] User can authenticate
- [ ] JOY button appears and animates
- [ ] Popup opens with 3 options
- [ ] Screenshot captures correctly
- [ ] Loading overlay displays
- [ ] AI response appears in popup
- [ ] Response can be copied
- [ ] Usage quota updates in Firestore
- [ ] Second request shows updated quota

## File Structure

```
lib/
├── widgets/
│   ├── joy_assistant_widget.dart    # Main floating button
│   ├── joy_popup.dart               # Popup with options
│   └── joy_overlay.dart             # Loading overlay
├── services/
│   └── ai_service.dart              # Firebase API calls
└── views/
    └── journal/
        └── journal_canvas_page.dart # Integration point

functions/
├── package.json
├── tsconfig.json
└── src/
    └── index.ts                     # Cloud Functions
```

## Next Steps

1. ✅ Widget components created
2. ✅ Cloud Functions implemented
3. ✅ AIService created
4. ⚠️ **Screenshot capture callback** - Implement canvas capture in journal_canvas_page
5. ⚠️ **Firebase deploy** - Deploy Cloud Functions
6. ⚠️ **Testing** - End-to-end testing
7. ⚠️ **Launch** - Release to production

## Support

For issues:
1. Check Cloud Functions logs: `firebase functions:log`
2. Verify Firebase configuration: `firebase projects:list`
3. Check Firestore security rules in Firebase Console
4. Verify Gemini API key and quota in Google Cloud Console
