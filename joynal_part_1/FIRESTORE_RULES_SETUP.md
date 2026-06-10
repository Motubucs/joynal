# Firestore & Firebase Storage Security Rules

## Overview

This document provides the complete security rules configuration for JOYNAL's JOY AI Assistant.

## Firestore Security Rules

### Location
Firebase Console → Firestore Database → Rules tab

### Complete Rules

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // ─────────────────────────────────────────
    // AI Usage Collection
    // ─────────────────────────────────────────
    // Users can only read/write their own AI usage document
    match /ai_usage/{email} {
      allow read, write: if request.auth != null && 
                           request.auth.token.email == email;
    }

    // ─────────────────────────────────────────
    // Journals Collection (existing)
    // ─────────────────────────────────────────
    // Users can read/write their own journals
    match /journals/{journalId} {
      allow read, write: if request.auth != null && 
                           request.auth.uid == resource.data.userId;
    }

    // ─────────────────────────────────────────
    // Users Collection (existing)
    // ─────────────────────────────────────────
    // Users can read/write their own profile
    match /users/{userId} {
      allow read, write: if request.auth != null && 
                           request.auth.uid == userId;
    }

    // ─────────────────────────────────────────
    // User uploaded images library (uploads panel)
    // ─────────────────────────────────────────
    match /user_uploaded_images/{imageId} {
      allow read, delete: if request.auth != null &&
                           request.auth.uid == resource.data.userId;
      allow create: if request.auth != null &&
                    request.auth.uid == request.resource.data.userId;
      allow update: if request.auth != null &&
                    request.auth.uid == resource.data.userId;
    }

    // ─────────────────────────────────────────
    // Deny everything else
    // ─────────────────────────────────────────
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

## Firebase Storage Rules

### Location
Firebase Console → Storage → Rules tab

### Complete Rules

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    // ─────────────────────────────────────────
    // AI Temporary Screenshots
    // ─────────────────────────────────────────
    // Authenticated users can upload temporary screenshots
    // Max size: 5MB
    // Auto-cleanup: 24 hours (via Cloud Function)
    match /ai_temp/{allPaths=**} {
      allow write: if request.auth != null && 
                      request.resource.size < 5 * 1024 * 1024;
      allow read: if false;  // Temp files should not be directly read
      allow delete: if request.auth != null;
    }

    // Journal canvas assets
    match /journal_images/{userId}/{allPaths=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    match /journal_drawings/{userId}/{allPaths=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    match /journal_thumbnails/{userId}/{allPaths=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }

    // Reusable image library (uploads panel)
    match /user_library_images/{userId}/{allPaths=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }

    // Profile photo
    match /pfp/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }

    // ─────────────────────────────────────────
    // Deny everything else
    // ─────────────────────────────────────────
    match /{allPaths=**} {
      allow read, write: if false;
    }
  }
}
```

## Firestore Collection Structure

### Collection: `ai_usage`

**Document ID**: User email address (e.g., `user@example.com`)

**Fields**:
```
{
  email: string,                    // User's email address
  totalRequests: number,            // Lifetime total requests
  totalTokens: number,              // Lifetime total tokens used
  remainingQuota: number,           // Remaining tokens this month (default: 500000)
  monthlyRequests: number,          // Requests made this month
  monthlyLimit: number,             // Monthly request limit (default: 100)
  tokenLimit: number,               // Monthly token limit (default: 500000)
  lastRequestAt: timestamp,         // Time of last request
  updatedAt: timestamp,             // Last update time
  createdAt: timestamp,             // Document creation time
}
```

**Example Document**:
```json
{
  "email": "user@example.com",
  "totalRequests": 25,
  "totalTokens": 24500,
  "remainingQuota": 475500,
  "monthlyRequests": 25,
  "monthlyLimit": 100,
  "tokenLimit": 500000,
  "lastRequestAt": "2024-01-15T14:32:00Z",
  "updatedAt": "2024-01-15T14:32:00Z",
  "createdAt": "2024-01-10T10:00:00Z"
}
```

## Setup Instructions

### Step 1: Update Firestore Rules

1. Go to Firebase Console
2. Select your project
3. Navigate to Firestore Database → Rules
4. Replace the default rules with the provided rules above
5. Click "Publish"

### Step 2: Update Storage Rules

1. Go to Firebase Console
2. Select your project
3. Navigate to Storage → Rules
4. Replace the default rules with the provided rules above
5. Click "Publish"

### Step 3: Initialize ai_usage Collection (Optional)

You can manually create documents or let them auto-create on first request:

**Manual Creation**:
1. In Firebase Console → Firestore Database
2. Click "Start Collection"
3. Collection ID: `ai_usage`
4. Document ID: First user's email
5. Add fields as shown above

**Auto-Creation**:
The Cloud Functions automatically create the document on first request.

## Security Features

### Authentication
- All rules require `request.auth != null`
- Ensures only authenticated users can access data

### User Isolation
- `ai_usage` documents are user-specific (keyed by email)
- Users can only access their own usage data
- Prevents cross-user quota fraud

### Storage Quotas
- Temporary files limited to 5MB each
- Auto-deleted after 24 hours
- Prevents storage abuse

### Write Permissions
- Temporary files are write-only (no read)
- Limits potential data exfiltration
- Forces cloud functions as intermediary

## Monitoring

### View Collection Size
```
Firebase Console → Firestore Database → Statistics
- Monitor total documents in ai_usage collection
- Watch quota usage growth over time
```

### Monitor Storage Usage
```
Firebase Console → Storage → Files
- Check ai_temp/ directory size
- Verify auto-cleanup is working (files deleted within 24h)
```

### View Request Patterns
```
Firebase Console → Functions → Logs
- Check Cloud Function execution logs
- Monitor error rates
- Track function durations
```

## Quota Management

### Adjust Limits

To modify quota limits, edit `functions/src/index.ts`:

```typescript
// Monthly request limit (default: 100)
if (monthlyCount >= 100) {
  throw new functions.https.HttpsError(...);
}

// Monthly token limit (default: 500,000)
if (currentUsage.remainingQuota <= 0) {
  throw new functions.https.HttpsError(...);
}
```

Then redeploy:
```bash
firebase deploy --only functions
```

### Per-User Quota Increase

For premium users, manually update their quota:

```javascript
// In Firestore Console:
// Edit ai_usage/{email}
{
  "monthlyLimit": 500,        // Increased from 100
  "tokenLimit": 5000000,      // Increased from 500,000
  "remainingQuota": 5000000   // Increased balance
}
```

## Testing Rules

### Local Testing with Emulator

```bash
# Start emulator
firebase emulators:start

# In another terminal, run tests
firebase test
```

### Manual Testing

Use Firebase Console's built-in testing interface:

1. Go to Firestore Rules tab
2. Click "Test your rules"
3. Enter test UID/email
4. Simulate read/write operations

### Example Tests

**Test 1: User can read own ai_usage**
- UID: test-uid
- Email: test@example.com
- Collection: ai_usage
- Document: test@example.com
- Operation: read
- Result: ✅ Allow

**Test 2: User cannot read other user's ai_usage**
- UID: test-uid
- Email: test@example.com
- Collection: ai_usage
- Document: other@example.com
- Operation: read
- Result: ❌ Deny

**Test 3: Unauthenticated user cannot access ai_usage**
- UID: None (unauthenticated)
- Collection: ai_usage
- Document: any
- Operation: read/write
- Result: ❌ Deny

## Troubleshooting

### "Permission denied" errors

**Cause**: User not authenticated or lacks permission
**Solution**:
1. Verify user is logged in: `FirebaseAuth.instance.currentUser != null`
2. Check email matches document ID in Firestore
3. Verify rules match above configuration

### "Rate limit exceeded"

**Cause**: Too many failed write attempts (Firebase security)
**Solution**: Wait 1-2 minutes before retrying

### Rules not updating

**Cause**: Cache or deployment delay
**Solution**:
1. Clear browser cache
2. Wait 30 seconds after publishing
3. Refresh Firebase Console
4. Check deployment status

### Quota not enforcing

**Cause**: Document doesn't exist or Cloud Functions not deployed
**Solution**:
1. Verify Cloud Functions deployed: `firebase deploy --only functions`
2. Check function logs: `firebase functions:log`
3. Manually create ai_usage document for testing

## Best Practices

1. **Regular Audits**: Review access patterns monthly
2. **Backup Rules**: Keep backup of security rules in version control
3. **Test Changes**: Always test rule changes before production
4. **Monitor Violations**: Check function logs for security violations
5. **Update Regularly**: Keep rules synchronized with app changes
6. **Document Changes**: Comment rule changes with dates and reasons

## References

- Firebase Firestore Security Rules: https://firebase.google.com/docs/firestore/security/start
- Firebase Storage Rules: https://firebase.google.com/docs/storage/security/start
- Rules Language Reference: https://firebase.google.com/docs/rules/rules-language
- Best Practices: https://firebase.google.com/docs/firestore/security/rules-query
