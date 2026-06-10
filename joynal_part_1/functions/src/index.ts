import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';
import { GoogleGenerativeAI } from '@google-cloud/generative-ai';
import axios from 'axios';

admin.initializeApp();

const db = admin.firestore();
const storage = admin.storage();

// Initialize Gemini
const genAI = new GoogleGenerativeAI(process.env.GEMINI_API_KEY || '');

// Helper: Verify user authentication and get email
async function verifyUserAndGetEmail(context: functions.https.CallableContext): Promise<string> {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated');
  }
  
  const uid = context.auth.uid;
  const userRecord = await admin.auth().getUser(uid);
  const email = userRecord.email;
  
  if (!email) {
    throw new functions.https.HttpsError('invalid-argument', 'User email not found');
  }
  
  return email;
}

// Helper: Check and update AI usage
async function checkAndUpdateUsage(email: string, estimatedTokens: number): Promise<void> {
  const usageRef = db.collection('ai_usage').doc(email);
  const usageDoc = await usageRef.get();
  
  let currentUsage = {
    totalRequests: 0,
    totalTokens: 0,
    remainingQuota: 500000,
    monthlyRequests: 0,
    lastRequestAt: new Date(),
  };
  
  if (usageDoc.exists) {
    currentUsage = usageDoc.data() as any;
  }
  
  // Check monthly limit (100 requests)
  const lastMonth = new Date();
  lastMonth.setMonth(lastMonth.getMonth() - 1);
  
  let monthlyCount = currentUsage.monthlyRequests;
  if (currentUsage.lastRequestAt && new Date(currentUsage.lastRequestAt.toDate()) < lastMonth) {
    monthlyCount = 0; // Reset monthly counter
  }
  
  if (monthlyCount >= 100) {
    throw new functions.https.HttpsError('resource-exhausted', 'Monthly AI request limit reached (100/month)');
  }
  
  // Check token quota (500k tokens/month)
  if (currentUsage.remainingQuota <= 0) {
    throw new functions.https.HttpsError('resource-exhausted', 'Monthly token quota exhausted');
  }
  
  // Update usage
  await usageRef.set({
    email,
    totalRequests: currentUsage.totalRequests + 1,
    totalTokens: currentUsage.totalTokens + estimatedTokens,
    remainingQuota: Math.max(0, currentUsage.remainingQuota - estimatedTokens),
    monthlyRequests: monthlyCount + 1,
    lastRequestAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  }, { merge: true });
}

// Helper: Download image from URL
async function downloadImage(url: string): Promise<Buffer> {
  try {
    const response = await axios.get(url, { responseType: 'arraybuffer' });
    return Buffer.from(response.data, 'binary');
  } catch (error) {
    throw new functions.https.HttpsError('invalid-argument', `Failed to download image: ${error}`);
  }
}

// Helper: Prepare image for Gemini (convert to base64)
async function prepareImageForGemini(imageUrl: string): Promise<string> {
  const imageBuffer = await downloadImage(imageUrl);
  return imageBuffer.toString('base64');
}

async function prepareImageData(data: any): Promise<string> {
  if (data.screenshotBase64) {
    return data.screenshotBase64;
  }
  if (data.screenshotUrl) {
    return await prepareImageForGemini(data.screenshotUrl);
  }
  throw new functions.https.HttpsError('invalid-argument', 'screenshotBase64 or screenshotUrl is required');
}

// Cloud Function 1: Summarize Journal
export const summarizeJournal = functions.https.onCall(async (data, context) => {
  const email = await verifyUserAndGetEmail(context);
  await checkAndUpdateUsage(email, 1000); // Estimated tokens
  
  const { screenshotUrl, journalTitle, journalText, journalDate } = data;
  
  if (!screenshotUrl && !data.screenshotBase64) {
    throw new functions.https.HttpsError('invalid-argument', 'screenshotBase64 or screenshotUrl is required');
  }
  
  try {
    const imageBase64 = await prepareImageData(data);
    
    const model = genAI.getGenerativeModel({ model: 'gemini-1.5-flash' });
    
    const prompt = `Analyze this journal entry screenshot and provide a concise summary.

Journal Title: ${journalTitle}
Journal Text: ${journalText}
Date: ${journalDate}

Please analyze:
- Visible text and content
- Layout and organization
- Drawings or visual elements
- Color choices
- Overall mood and tone
- Productivity themes

Provide a brief, insightful summary (2-3 sentences) that captures the essence of this journal entry, including detected mood and emotional tone.`;
    
    const response = await model.generateContent([
      {
        inlineData: {
          data: imageBase64,
          mimeType: 'image/png',
        },
      },
      prompt,
    ]);
    
    const summary = response.response.text();
    
    return { summary };
  } catch (error) {
    console.error('Error in summarizeJournal:', error);
    throw new functions.https.HttpsError('internal', `Gemini API error: ${error}`);
  }
});

// Cloud Function 2: Suggest Journal Changes
export const suggestJournalChanges = functions.https.onCall(async (data, context) => {
  const email = await verifyUserAndGetEmail(context);
  await checkAndUpdateUsage(email, 1200); // Estimated tokens
  
  const { screenshotUrl, journalTitle, journalText, journalDate } = data;
  
  if (!screenshotUrl && !data.screenshotBase64) {
    throw new functions.https.HttpsError('invalid-argument', 'screenshotBase64 or screenshotUrl is required');
  }
  
  try {
    const imageBase64 = await prepareImageData(data);
    
    const model = genAI.getGenerativeModel({ model: 'gemini-1.5-flash' });
    
    const prompt = `Analyze this journal entry screenshot and provide constructive suggestions for improvement.

Journal Title: ${journalTitle}
Journal Text: ${journalText}
Date: ${journalDate}

Please analyze and suggest improvements in these areas:
1. Layout and visual balance
2. Emotional tone and mood enhancement
3. Color psychology and visual appeal
4. Organization and clarity
5. Productivity and focus elements

Provide 3-5 specific, actionable suggestions (bullet points) to improve the journal entry.`;
    
    const response = await model.generateContent([
      {
        inlineData: {
          data: imageBase64,
          mimeType: 'image/png',
        },
      },
      prompt,
    ]);
    
    const suggestions = response.response.text();
    
    return { suggestions };
  } catch (error) {
    console.error('Error in suggestJournalChanges:', error);
    throw new functions.https.HttpsError('internal', `Gemini API error: ${error}`);
  }
});

// Cloud Function 3: Generate Journal Ideas
export const generateJournalIdeas = functions.https.onCall(async (data, context) => {
  const email = await verifyUserAndGetEmail(context);
  await checkAndUpdateUsage(email, 1000); // Estimated tokens
  
  const { screenshotUrl, journalTitle, journalText, journalDate } = data;
  
  if (!screenshotUrl && !data.screenshotBase64) {
    throw new functions.https.HttpsError('invalid-argument', 'screenshotBase64 or screenshotUrl is required');
  }
  
  try {
    const journalDateTime = new Date(journalDate);
    const month = journalDateTime.toLocaleString('default', { month: 'long' });
    const dayOfYear = Math.floor((journalDateTime.getTime() - new Date(journalDateTime.getFullYear(), 0, 0).getTime()) / 86400000);
    
    const imageBase64 = await prepareImageData(data);
    
    const model = genAI.getGenerativeModel({ model: 'gemini-1.5-flash' });
    
    const prompt = `Based on this journal entry screenshot, generate inspiring ideas for future journaling and productivity.

Journal Title: ${journalTitle}
Journal Text: ${journalText}
Date: ${journalDate} (${month})

Current context:
- The user is actively journaling and reflecting
- They seem interested in personal growth and productivity
- Current journal theme: ${journalTitle}

Please provide:
1. 3-4 unique journaling prompts tailored to their current focus
2. Productivity tips relevant to the time of year (${month})
3. Creative journaling ideas they could explore
4. Reflective questions to deepen self-awareness

Format as actionable, inspiring suggestions that feel personalized to their journey.`;
    
    const response = await model.generateContent([
      {
        inlineData: {
          data: imageBase64,
          mimeType: 'image/png',
        },
      },
      prompt,
    ]);
    
    const ideas = response.response.text();
    
    return { ideas };
  } catch (error) {
    console.error('Error in generateJournalIdeas:', error);
    throw new functions.https.HttpsError('internal', `Gemini API error: ${error}`);
  }
});

// Scheduled function to clean up old temporary screenshots (optional)
export const cleanupTempScreenshots = functions.pubsub
  .schedule('every 24 hours')
  .onRun(async () => {
    try {
      const bucket = storage.bucket();
      const [files] = await bucket.getFiles({ prefix: 'ai_temp/' });
      
      const oneDayAgo = new Date(Date.now() - 24 * 60 * 60 * 1000);
      
      for (const file of files) {
        const [metadata] = await file.getMetadata();
        const createdTime = new Date(metadata.timeCreated);
        
        if (createdTime < oneDayAgo) {
          await file.delete();
          console.log(`Deleted old temporary file: ${file.name}`);
        }
      }
      
      return null;
    } catch (error) {
      console.error('Error in cleanupTempScreenshots:', error);
      return null;
    }
  });
