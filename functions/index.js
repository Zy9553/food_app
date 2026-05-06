const functions = require('firebase-functions');
const admin = require('firebase-admin');

admin.initializeApp();

const db = admin.firestore();
const MODEL = 'llama-3.1-8b-instant';

exports.aiNutritionCoach = functions
  .runWith({ timeoutSeconds: 20, memory: '256MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth?.uid) {
      throw new functions.https.HttpsError('unauthenticated', '請先登入');
    }

    const message = toText(data?.message);
    if (!message) {
      throw new functions.https.HttpsError('invalid-argument', '請輸入問題');
    }

    if (message.length > 500) {
      throw new functions.https.HttpsError(
        'invalid-argument',
        '問題字數過長，請縮短至 500 字內',
      );
    }

    const inputDateKey = toText(data?.dateKey);
    const dateKey = isValidDateKey(inputDateKey)
      ? inputDateKey
      : buildDateKey(new Date());

    const profileSnap = await db
      .collection('users')
      .doc(context.auth.uid)
      .get();
    if (!profileSnap.exists) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        '尚未建立使用者基本資料',
      );
    }

    const profileData = profileSnap.data() || {};
    const profile = {
      age: toNumber(profileData.age),
      gender: toText(profileData.gender),
      heightCm: toNumber(profileData.heightCm),
      weightKg: toNumber(profileData.weightKg),
      goal: toText(profileData.goal),
    };

    const summary = await readDailySummary(context.auth.uid, dateKey);

    const apiKey =
      process.env.GROQ_API_KEY || functions.config().groq?.key || '';
    if (!apiKey) {
      throw new functions.https.HttpsError(
        'failed-precondition',
        '尚未設定 GROQ_API_KEY',
      );
    }

    const response = await fetch('https://api.groq.com/openai/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model: MODEL,
        temperature: 0.3,
        max_tokens: 400,
        messages: [
          { role: 'system', content: buildSystemPrompt() },
          {
            role: 'user',
            content: buildUserPrompt({
              profile,
              summary,
              question: message,
              dateKey,
            }),
          },
        ],
      }),
    });

    if (!response.ok) {
      const detail = await safeReadText(response);
      console.error('Groq response error:', response.status, detail);
      throw new functions.https.HttpsError(
        'internal',
        'AI 服務忙碌，請稍後再試',
      );
    }

    const payload = await response.json();
    const reply = payload?.choices?.[0]?.message?.content?.trim();
    if (!reply) {
      throw new functions.https.HttpsError('internal', 'AI 回覆失敗');
    }

    return { reply };
  });

async function readDailySummary(uid, dateKey) {
  const foodsSnap = await db
    .collection('users')
    .doc(uid)
    .collection('daily_logs')
    .doc(dateKey)
    .collection('foods')
    .get();

  const totals = {
    calories: 0,
    protein: 0,
    carbs: 0,
    fat: 0,
  };

  foodsSnap.forEach((doc) => {
    const data = doc.data() || {};
    totals.calories += clampNumber(data.calories);
    totals.protein += clampNumber(data.protein);
    totals.carbs += clampNumber(data.carbs);
    totals.fat += clampNumber(data.fat);
  });

  return totals;
}

function buildSystemPrompt() {
  return [
    '你是一位溫和、實用、以健康為優先的 AI 營養師。你可以根據使用者的身體資料、今日攝取量、目標，給出一般飲食建議。但你不能做醫療診斷，也不能取代醫師或營養師。',
    '',
    '規則：',
    '- 不要給極端節食建議',
    '- 不要建議危險減重方式',
    '- 不要診斷疾病',
    '- 若涉及疾病、懷孕、糖尿病、腎臟病、飲食疾患等情況，建議使用者諮詢專業醫師或營養師',
    '- 回覆要簡短、具體、可執行',
    '- 盡量用繁體中文',
    '',
    '建議回覆包含：今日狀況簡短評估、可能不足或過量、下一餐建議、一句鼓勵。',
  ].join('\n');
}

function buildUserPrompt({ profile, summary, question, dateKey }) {
  const ageText = profile.age > 0 ? `${profile.age} 歲` : '未提供';
  const genderText = profile.gender || '未提供';
  const heightText = profile.heightCm > 0 ? `${profile.heightCm} cm` : '未提供';
  const weightText = profile.weightKg > 0 ? `${profile.weightKg} kg` : '未提供';
  const goalText = profile.goal || '未提供';

  return [
    '使用者資料：',
    `- 年齡：${ageText}`,
    `- 性別：${genderText}`,
    `- 身高：${heightText}`,
    `- 體重：${weightText}`,
    `- 目標：${goalText}`,
    '',
    `今日攝取（${dateKey}）：`,
    `- 熱量：${formatCalories(summary.calories)} kcal`,
    `- 蛋白質：${formatMacro(summary.protein)} g`,
    `- 碳水：${formatMacro(summary.carbs)} g`,
    `- 脂肪：${formatMacro(summary.fat)} g`,
    '',
    '使用者問題：',
    question,
  ].join('\n');
}

function toText(value) {
  if (value == null) return '';
  return String(value).trim();
}

function toNumber(value) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed)) return 0;
  return parsed;
}

function clampNumber(value) {
  const parsed = toNumber(value);
  if (!Number.isFinite(parsed) || parsed < 0) return 0;
  return parsed;
}

function formatCalories(value) {
  return Math.round(clampNumber(value)).toString();
}

function formatMacro(value) {
  return clampNumber(value).toFixed(1);
}

function buildDateKey(date) {
  const year = date.getFullYear().toString().padStart(4, '0');
  const month = (date.getMonth() + 1).toString().padStart(2, '0');
  const day = date.getDate().toString().padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function isValidDateKey(value) {
  return /^\d{4}-\d{2}-\d{2}$/.test(value);
}

async function safeReadText(response) {
  try {
    return await response.text();
  } catch (_) {
    return '';
  }
}
