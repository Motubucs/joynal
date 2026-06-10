# JOY AI Assistant - Firebase Setup Guide

## Environment Configuration

### 1. Set Gemini API Key

The API key must be stored securely in Firebase Functions environment variables. **NEVER commit this to version control.**

```bash
firebase functions:config:set gemini.api_key="YOUR_API_KEY"
```

To retrieve the currently set key:
```bash
firebase functions:config:get
```

To unset:
```bash
firebase functions:config:unset gemini.api_key
```

### 2. Deploy Cloud Functions

```bash
# From the project root
firebase deploy --only functions
```

### 3. Firestore Collections

Ensure these Firestore collections and security rules are in place:

#### Collection: `ai_usage`
- Document ID: user email address
- Fields:
  - `email` (string) - User email
  - `totalRequests` (number) - Lifetime request count
  - `totalTokens` (number) - Lifetime token count
  - `remainingQuota` (number) - Remaining tokens for month (default: 500000)
  - `monthlyRequests` (number) - Monthly request count
  - `lastRequestAt` (timestamp) - Last AI request time
  - `updatedAt` (timestamp) - Last update time

#### Firestore Security Rules

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Allow authenticated users to read/write their own AI usage
    match /ai_usage/{email} {
      allow read, write: if request.auth != null && request.auth.token.email == email;
    }
    
    // ... rest of your security rules
  }
}
```

### 4. Firebase Storage Rules

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    // Allow authenticated users to upload temporary AI screenshots
    match /ai_temp/{allPaths=**} {
      allow write: if request.auth != null && request.resource.size < 5 * 1024 * 1024; // 5MB max
      allow read: if false; // Temporary files should not be directly accessed
    }
    
    // ... rest of your storage rules
  }
}
```

### 5. Flutter Configuration

Ensure `cloud_functions` and `cloud_firestore` are up to date in `pubspec.yaml`:

```yaml
dependencies:
  cloud_functions: ^6.1.0
  cloud_firestore: ^6.2.0
  firebase_storage: ^13.2.0
```

### 6. Usage Limits

The JOY AI assistant enforces:
- **100 requests per month** per user
- **500,000 tokens per month** per user
- **5 MB max file size** for temporary screenshots

These can be modified in `functions/src/index.ts` in the `checkAndUpdateUsage()` function.

### 7. Gemini Model

Currently using `gemini-1.5-flash` for fast, cost-effective responses. To use a different model:

Edit `functions/src/index.ts` and change:
```typescript
const model = genAI.getGenerativeModel({ model: 'gemini-1.5-flash' });
// to:
const model = genAI.getGenerativeModel({ model: 'gemini-2.0-flash' }); // or other model
```

### 8. Local Development

To test Cloud Functions locally:

```bash
# Start the emulator
firebase emulators:start

# In another terminal, deploy to emulator
firebase deploy --only functions --force
```

## Security Notes

1. **API Key**: Never expose the Gemini API key in Flutter code
2. **Authentication**: All Cloud Functions require Firebase Authentication
3. **Rate Limiting**: Implement rate limiting via usage tracking
4. **Token Tracking**: Each function call updates the `ai_usage` document
5. **Temporary Files**: `ai_temp/` files are auto-deleted after 24 hours

## Troubleshooting

### "User must be authenticated" error
- Ensure user is logged in before calling Cloud Functions
- Check Firebase Authentication configuration

### "Gemini API error" messages
- Verify the API key is set correctly: `firebase functions:config:get`
- Check quota usage in Google Cloud Console
- Verify API is enabled in Google Cloud Project

### Quota exceeded
- User has reached 100 requests/month or 500k tokens/month
- Quotas reset monthly
- Modify limits in `checkAndUpdateUsage()` if needed

### Images not processing
- Verify screenshot URL is publicly accessible
- Check Firebase Storage permissions
- Ensure image is valid PNG format
