# دليل إعداد Google OAuth لمشروع StockFlow

> **الإصدار**: 1.0  
> **آخر تحديث**: 1 أغسطس 2026  
> **المشاريع ذات الصلة**: Google Cloud Console, Supabase Dashboard, Flutter Web

---

## 📑 جدول المحتويات

1. [نظرة عامة](#-نظرة-عامة)
2. [الخطوة 1: إعداد Google Cloud Console](#-الخطوة-1-إعداد-google-cloud-console)
3. [الخطوة 2: إعداد Supabase Dashboard](#-الخطوة-2-إعداد-supabase-dashboard)
4. [الخطوة 3: تشغيل التطبيق محلياً](#-الخطوة-3-تشغيل-التطبيق-محلياً)
5. [الخطوة 4: فهم تدفق OAuth في التطبيق](#-الخطوة-4-فهم-تدفق-oauth-في-التطبيق)
6. [الخطوة 5: استكشاف الأخطاء الشائعة وإصلاحها](#-الخطوة-5-استكشاف-الأخطاء-الشائعة-وإصلاحها)
7. [الملفات ذات الصلة في الكود](#-الملفات-ذات-الصلة-في-الكود)

---

## 🌐 نظرة عامة

يستخدم مشروع StockFlow تدفق **OAuth 2.0 مع PKCE** لتسجيل الدخول عبر Google، مع دعم منصتي الويب والموبايل من خلال طبقة Supabase Auth الوسطى.

**مكونات النظام**:
```
المستخدم ← Flutter App ← Supabase Auth ← Google OAuth 2.0
                              ↓
                     Session Storage (Memory + Supabase)
```

**الصلاحيات المطلوبة (Scopes)**:
- `openid` — مصادقة المستخدم
- `email` — الحصول على البريد الإلكتروني
- `profile` — الحصول على الاسم والصورة الشخصية
- `https://www.googleapis.com/auth/drive.file` — الوصول إلى ملفات النسخ الاحتياطي في Google Drive

---

## 🛠️ الخطوة 1: إعداد Google Cloud Console

### 1.1 إنشاء مشروع جديد (أو استخدام مشروع موجود)

1. افتح [Google Cloud Console](https://console.cloud.google.com/)
2. من القائمة العلوية → اختر **Select a Project** → **New Project**
3. أدخل اسم المشروع (مثال: `StockFlow App`)
4. اختر المنظمة والموقع إن وجد → اضغط **Create**
5. انتظر ثوانٍ حتى يتم إنشاء المشروع

### 1.2 تفعيل Google Drive API (اختياري — للنسخ الاحتياطي)

1. من الشريط الجانبي الأيسر → **APIs & Services** → **Enabled APIs & services**
2. اضغط **+ ENABLE APIS AND SERVICES** في الأعلى
3. ابحث عن **Google Drive API** → اختره → اضغط **ENABLE**

### 1.3 إعداد شاشة موافقة OAuth (OAuth Consent Screen)

> ⚠️ **هذه الخطوة إلزامية** قبل إنشاء Client ID

1. من الشريط الجانبي → **APIs & Services** → **OAuth consent screen**
2. اختر نوع التطبيق:
   - **External** — لأي مستخدم لديه حساب Google (موصى به للإنتاج والتطوير)
   - **Internal** — لمستخدمي مؤسسة Google Workspace فقط
3. اضغط **Create**

#### صفحة OAuth consent screen - معلومات التطبيق:
| الحقل | القيمة المقترحة |
|--------|-----------------|
| App name | `StockFlow - إدارة المخزون والمبيعات` |
| User support email | بريدك الداعم |
| App logo | شعار التطبيق (اختياري) |
| Application home page | رابط الموقع الرسمي (اختياري) |
| Application privacy policy link | رابط سياسة الخصوصية (اختياري للتطوير) |
| Application terms of service link | رابط شروط الخدمة (اختياري) |

#### Authorized domains:
أضف النطاقات التالية (في حال نشر التطبيق):
- `supabase.co` (للاتصال بـ Supabase)
- نطاق تطبيقك في الإنتاج (مثال: `stockflow.app`)

#### Developer contact information:
أدخل بريدك الإلكتروني → اضغط **SAVE AND CONTINUE**

#### صفحة Scopes:
1. اضغط **ADD OR REMOVE SCOPES**
2. ابحث وأضف النطاقات التالية:
   - `.../auth/userinfo.email`
   - `.../auth/userinfo.profile`
   - `openid`
   - `.../auth/drive.file` (للنسخ الاحتياطي - اختياري)
3. اضغط **UPDATE** → **SAVE AND CONTINUE**

#### صفحة Test users (للمستخدمين التجريبيين):
> ⚠️ إذا اخترت **External** و **Publishing status = Testing**، ف**فقط** المستخدمون المضافون هنا يمكنهم تسجيل الدخول!

1. اضغط **+ ADD USERS**
2. أضف عناوين البريد الإلكتروني لفريق التطوير والمختبرين
3. اضغط **ADD** → **SAVE AND CONTINUE**

#### صفحة Summary:
راجع الإعدادات → اضغط **BACK TO DASHBOARD**

### 1.4 إنشاء OAuth 2.0 Client IDs

سوف تحتاج إلى **Client IDين منفصلين**: واحد للويب وواحد لأندرويد/آي أو إس.

---

#### 🔷 Client ID الأول: Web application

> يستخدم من قبل Supabase للتواصل مع Google عند تشغيل التطبيق على الويب

1. من الشريط الجانبي → **APIs & Services** → **Credentials**
2. اضغط **+ CREATE CREDENTIALS** في الأعلى → اختر **OAuth client ID**
3. من القائمة **Application type** → اختر **Web application**
4. **Name**: أدخل اسماً واضحاً (مثال: `StockFlow Web Client`)
5. **Authorized JavaScript origins** (أصول JS المصرح بها):
   ```
   http://localhost:5000        (للتطوير المحلي)
   http://127.0.0.1:5000        (بديل للتطوير)
   https://your-production-domain.com  (للإنتاج - استبدل بالنطاق الخاص بك)
   ```
6. **Authorized redirect URIs** (روابط إعادة التوجيه المصرح بها):
   ```
   http://localhost:5000
   http://127.0.0.1:5000
   https://your-production-domain.com
   ```
   > 💡 يمكنك أيضاً إضافة روابط Supabase Auth الخاصة إذا ظهرت في رسائل الخطأ.

7. اضغط **CREATE**

📋 **احفظ القيمتان التاليتان في مكان آمن**:
- **Client ID** — ستبدو مثل: `123456789-abcdefghijklmnopqrstuvwxyz.apps.googleusercontent.com`
- **Client Secret** — ستبدو مثل: `GOCSPX-xxxxxxxxxxxxxxxxxxxxx`

---

#### 📱 Client ID الثاني: Android (اختياري - إذا كنت تدعم أندرويد)

1. **CREATE CREDENTIALS** → **OAuth client ID**
2. **Application type**: `Android`
3. **Name**: `StockFlow Android Client`
4. **Package name**: يجب أن يتطابق مع `applicationId` في `android/app/build.gradle.kts` (مثال: `com.stockflow.stockflow`)
5. **SHA-1 certificate fingerprint**:
   - للحصول على SHA-1 من Keystore للتطوير:
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
     ```
   - انسخ قيمة SHA-1 وألصقها
6. اضغط **CREATE**

---

#### 🍎 Client ID الثالث: iOS (اختياري - إذا كنت تدعم iOS)

1. **CREATE CREDENTIALS** → **OAuth client ID**
2. **Application type**: `iOS`
3. **Name**: `StockFlow iOS Client`
4. **Bundle ID**: من `ios/Runner.xcodeproj/project.pbxproj` أو Xcode
5. **App Store ID** و **Team ID**: اختياري للتطوير
6. اضغط **CREATE**

---

## 🗄️ الخطوة 2: إعداد Supabase Dashboard

### 2.1 فتح إعدادات Auth في Supabase

1. افتح [Supabase Dashboard](https://supabase.com/dashboard)
2. اختر مشروع StockFlow الخاص بك
3. من الشريط الجانبي الأيسر → **Authentication** → **Providers**

### 2.2 تفعيل Google Provider

1. من قائمة Providers → ابحث عن **Google** → اضغط عليه
2. بدّل المفتاح **Enabled** إلى وضع التشغيل ✅
3. أدخل القيم التي حفظتها من Google Cloud Console:
   - **Client ID**: الصق Web Client ID (**لا** تستخدم Android/iOS Client ID هنا!)
   - **Client Secret**: الصق Client Secret المقابل لنفس الـ Client ID
4. **Authorized Client IDs**: (اختياري) أضف هنا Android و iOS Client IDs إن وجدت، مفصولة بفواصل
5. **Skip URL configuration check**: اتركه مطفأ أثناء التطوير

### 2.3 إعداد Redirect URLs في Supabase

> 🚨 **الأهم من أي شيء!** إذا كانت هذه القائمة غير صحيحة، ستحصل دائماً على خطأ `Redirect URI mismatch`.

1. من الشريط الجانبي في Supabase → **Authentication** → **URL Configuration**
2. ضمن **Redirect URLs** → اضغط **+ Add URL** وأضف الروابط التالية واحدة تلو الأخرى:

```
# للتطوير المحلي على الويب (المنفذ 5000 مهم!)
http://localhost:5000
http://127.0.0.1:5000
http://localhost:5000/
http://127.0.0.1:5000/

# للموبايل أندرويد - استبدل بالـ scheme الخاص بك
io.supabase.stockflow://login-callback

# للإنتاج (استبدل بالنطاق الخاص بك):
https://your-production-domain.com
https://www.your-production-domain.com
```

3. **Site URL** (في نفس الصفحة):
   - للتطوير: `http://localhost:5000`
   - للإنتاج: `https://your-production-domain.com`

4. اضغط **Save**

---

## 🚀 الخطوة 3: تشغيل التطبيق محلياً

### 3.1 الأمر الصحيح لتشغيل Flutter Web

> ⚠️ **المنفذ 5000 مهم جداً** — يجب أن يتطابق مع ما ضفته في Google و Supabase Redirect URIs!

```bash
cd "c:\Users\Zakria Masri\Desktop\koda flutter"
flutter run -d chrome --web-port=5000
```

أو باستخدام VS Code: افتح Command Palette → `Flutter: Select Device` → اختر Chrome → ثم شغّل مع الوسيطة `--web-port=5000`.

**للتأكد من المنفذ**: بعد التشغيل، تأكد أن شريط العنوان في Chrome يظهر:
```
http://localhost:5000/
```
إذا كان أي منفذ آخر (مثل 50xxx عشوائي) → أوقف التشغيل واستخدم الأمر أعلاه.

### 3.2 إعدادات Chrome المهمة

#### ❌ لا تستخدم وضع Guest أو وضع التصفح المتخفي
يمنع Google OAuth أحياناً التسجيل من هذه الأوضاع.

#### ✅ استخدم Chrome Profile عادي (مسجل دخول به)
1. في أعلى يمين Chrome → اضغط على أيقونة الملف الشخصي
2. تأكد أنك داخل Profile عادي (ليس Guest)
3. إذا لزم الأمر: أنشئ Profile جديداً أو استخدم حساباً مسجلاً دخولاً به

#### ✅ مسح بيانات الموقع إذا تعثرت الجلسات:
1. افتح `http://localhost:5000`
2. اضغط على أيقونة القفل 🔒 بجانب شريط العنوان → **Site settings**
3. **Clear data** أو **Reset permissions**
4. أعد تحميل الصفحة

### 3.3 (اختياري) تمرير متغيرات البيئة عند التشغيل

لإلغاء تجاهل القيم الافتراضية في `Environment` class:

```bash
flutter run -d chrome --web-port=5000 \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY \
  --dart-define=APP_FLAVOR=development \
  --dart-define=WEB_DEV_PORT=5000
```

أو على Windows PowerShell (سطر واحد):
```powershell
flutter run -d chrome --web-port=5000 --dart-define=SUPABASE_URL=https://pijfwpscemnkyaridfla.supabase.co --dart-define=APP_FLAVOR=development
```

---

## 🔄 الخطوة 4: فهم تدفق OAuth في التطبيق

### 4.1 مخطط التدفق المفصل

```
  ┌─────────────────────────────────────────────────────────────────┐
  │                    شاشة اختيار الحساب                           │
  │  [profile_select_screen.dart]                                   │
  │                     ┌─────────────────────┐                     │
  │                     │ تسجيل الدخول بــ Google  │ ← المستخدم يضغط │
  │                     └──────────┬──────────┘                     │
  └────────────────────────────────┼────────────────────────────────┘
                                   │
                                   ▼
  ┌─────────────────────────────────────────────────────────────────┐
  │ GoogleAuthService.signInWithGoogle()                            │
  │  [google_auth_service.dart]                                     │
  │   1. يحدد المنصة (Web / Android / iOS)                          │
  │   2. يحسب redirectUri من Environment.redirectUri                │
  │   3. الويب: _signInWithGoogleWeb()                              │
  │      الموبايل: _signInWithGoogleNative() → Fallback إلى         │
  │                  google_sign_in SDK في حال فشل Supabase OAuth   │
  └────────────────────────────────┬────────────────────────────────┘
                                   │
                                   ▼
  ┌─────────────────────────────────────────────────────────────────┐
  │ supabase.auth.signInWithOAuth(google)                           │
  │  [supabase_service.dart + supabase_client.dart]                 │
  │   - يُمرر: redirectTo = Environment.redirectUri                 │
  │   - يُمرر: scopes = openid email profile drive.file             │
  │   - Supabase يُنشئ PKCE state + verifier تلقائياً               │
  └────────────────────────────────┬────────────────────────────────┘
                                   │
                                   ▼ Flutter Web يُحول الصفحة تلقائياً
                    ┌──────────────────────────────┐
                    │                              │
                    ▼                              ▼
       ┌──────────────────────┐       ┌───────────────────────────┐
       │  accounts.google.com │       │  صفحة الموافقة OAuth      │
       │  اسم المستخدم/كلمة   │       │  السماح لـ StockFlow؟     │
       │  المرور              │       │  [Allow] ← المستخدم يضغط │
       └──────────┬───────────┘       └────────────┬──────────────┘
                  │                                 │
                  └───────────────┬─────────────────┘
                                  ▼
              Google يصدر authorization code ويعيد التوجيه إلى
             ┌──────────────────────────────────────────────────┐
             │ http://localhost:5000/?code=AUTH_CODE&state=... │
             └────────────────────┬─────────────────────────────┘
                                  │
                                  ▼
    ┌────────────────────────────────────────────────────────────────┐
    │  Flutter يعيد تحميل الصفحة تلقائياً                            │
    │  initState() في ProfileSelectScreen:                           │
    │    └─► _maybeHandleOAuthCallback()                             │
    │         └─► SupabaseService.handleOAuthCallback()              │
    │              1. يكتشف ?code= في URL                            │
    │              2. يستدعي supabase.auth.exchangeCodeForSession() │
    │                 (يُرسل الكود + PKCE verifier إلى Supabase)     │
    │              3. Supabase يتواصل مع Google خلف الكواليس        │
    │                 لتبادل الكود بـ access_token + refresh_token  │
    │              4. تُخزّن الجلسة تلقائياً في Supabase Auth       │
    └───────────────────────────────┬────────────────────────────────┘
                                    │
                                    ▼
    ┌────────────────────────────────────────────────────────────────┐
    │  AppState (Provider)                                           │
    │   [app_state.dart]                                             │
    │   • oauthSession = supabase.auth.currentSession                │
    │   • googleUser = session.user                                  │
    │   • تشغيل runBackgroundBackupIfDue()                           │
    │   • notifyListeners() → GoRouter يُعيد بناء المسارات          │
    └───────────────────────────────┬────────────────────────────────┘
                                    │
                                    ▼
    ┌────────────────────────────────────────────────────────────────┐
    │  NavigationGuard                                              │
    │   [navigation_guard.dart]                                     │
    │   يقرأ: authLevel = googleOAuth (أو localProfile أولوية أعلى)│
    │   الشرط: auth داخل /auth و hasSession=True ──► go('/tabs')   │
    └───────────────────────────────┬────────────────────────────────┘
                                    │
                                    ▼
                         🎉 الشاشة الرئيسية /tabs
                      (الماسح الضوئي للباركود)
```

### 4.2 أين تُخزّن جلسة المستخدم؟

| طبقة التخزين | المحتوى | مدة الصلاحية |
|-------------|---------|--------------|
| **Supabase Auth (المصدر الأساسي للحقيقة)** | `Session` كاملة (access_token, refresh_token, expires_in, provider_token لـ Google Drive) | حسب expires_in (عادة 1 ساعة للـ access token) |
| **Memory Cache داخل GoogleAuthService** | نسخة من التوكنات مع `expiresAt` ناقصاً 5 دقائق هامش | حتى يتم مسح التطبيق من الذاكرة |
| **Supabase Storage Local (Web IndexedDB / Mobile Secure Storage)** | يُدار تلقائياً من حزمة `supabase_flutter` | حتى انتهاء صلاحية الـ refresh token أو تسجيل الخروج |
| **SharedPreferences (app_state)** | علامة `google_session` لاستعادة الجلسة عند فتح التطبيق مرة أخرى | دائم حتى تسجيل الخروج |

**استعادة الجلسة بعد إعادة فتح التطبيق**:
1. `main()` → `initializeSupabase()` → Supabase تستعيد الجلسة من التخزين المحلي
2. `AppState.initializeApp()` → يتحقق من `supabase.auth.currentSession`
3. إذا وجدت جلسة صالحة → يُحدّث الحالة ويسمح بالوصول مباشرة إلى `/tabs`

---

## 🔧 الخطوة 5: استكشاف الأخطاء الشائعة وإصلاحها

### ❌ الخطأ 1: `Redirect URI mismatch`

**الرسالة النموذجية (في صفحة Google)**:
> `Error 400: redirect_uri_mismatch. The redirect URI in the request, http://localhost:5000, does not match the ones authorized for the OAuth client.`

**الأسباب الممكنة والإصلاح**:

| السبب | طريقة الإصلاح |
|--------|---------------|
| نسيان إضافة الـ URI في Google Cloud Console | افتح Credentials → Web Client ID → أضف الـ URI بدقة إلى `Authorized redirect URIs` واحفظ (انتظر 2-5 دقائق للتطبيق) |
| نسيان إضافة الـ URI في Supabase Auth → URL Configuration | افتح Supabase → Authentication → URL Configuration → أضف نفس الـ URI إلى قائمة `Redirect URLs` |
| منفذ مختلف عن 5000 | شغّل بـ `flutter run --web-port=5000` أو أضف المنفذ الجديد إلى كلا القائمتين |
| trailing slash `/` في الروابط | أضف كلاً من `http://localhost:5000` و `http://localhost:5000/` في القائمتين |
| HTTP vs HTTPS | Dev يمكنه أن يكون HTTP، لكن Prod يجب أن يكون HTTPS كله |
| استخدمت Android/iOS Client ID بدل Web Client ID في Supabase | في Supabase Providers → Google → استخدم Web Client ID **فقط** |

**أداة مساعدة**: افتح Console للمتصفح (F12) → Tab **Network** → تأكد من تسجيل الدخول، ثم ابحث في الطلبات عن طلب إلى `accounts.google.com` وانقر عليه → Tab **Headers** → ابحث عن `redirect_uri=` في Query String Parameters. هذا هو الـ URI الحقيقي الذي يُرسل — انسخه وأضفه إلى Google و Supabase.

---

### ❌ الخطأ 2: جلسة معطوبة أو تسجيل الدخول يتكرر

**الأعراض**:
- بعد إعادة التوجيه، تعود تلقائياً إلى `/auth`
- تظهر رسالة تحميل لانهائية
- تسجيل الدخول ينجح في Google لكن التطبيق لا يعتقد ذلك

**الإصلاحات**:

1. **أول شيء**: افتح DevTools Console (F12) في Chrome واطبع الجلسة:
   ```javascript
   // في Console
   console.log('Local Storage:', JSON.stringify(window.localStorage, null, 2));
   console.log('Session Storage:', JSON.stringify(window.sessionStorage, null, 2));
   ```

2. **مسح بيانات الموقع**: شريط العنوان → 🔒 → Site settings → **Clear data**

3. **مسح جلسة Supabase من داخل التطبيق**:
   إذا كان التطبيق يفتح، استخدم زر تسجيل الخروج. وإذا لم يكن متاحاً، نفّذ في Console:
   ```javascript
   localStorage.clear(); sessionStorage.clear(); location.reload();
   ```

4. **التحقق من Navigation Guard**: تأكد أن `isAuthLoading` لا يبقى `true` للأبد (راجع Logs في Console الخاصة بـ `[NavigationGuard]`).

5. **CORS / Supabase**: تأكد أن Supabase Project URL صحيح في `Environment.supabaseUrl` وله صيغة `https://<ref>.supabase.co` بدون شرطة مائلة في النهاية.

---

### ❌ الخطأ 3: أخطاء CORS على Flutter Web

**الرسالة النموذجية (في Console)**:
> `Access to XMLHttpRequest at 'https://pijfwpscemnkyaridfla.supabase.co/auth/v1/token' from origin 'http://localhost:5000' has been blocked by CORS policy.`

**الإصلاح**:
1. افتح Supabase Dashboard → **Authentication** → **URL Configuration**
2. تأكد أن `http://localhost:5000` موجود في قائمة Redirect URLs
3. افتح قسم **Settings → API** (أو Authentication → Settings) → ابحث عن **CORS Origins** أو **Allowed Origins** وأضف:
   ```
   http://localhost:5000
   http://127.0.0.1:5000
   ```
4. انتظر دقيقتين ثم أعد تحميل التطبيق

ملاحظة: في Flutter Web، يتم حقن CSP تلقائياً عبر `web/index.html`. لا تحذف سطور CSP. تأكد أن سطر CSP يحتوي على نطاقك في Supabase:
```
*.supabase.co
```

---

### ❌ الخطأ 4: Google Sign-In يظهر شاشة فارغة أو يغلق فوراً على الويب

**الأسباب**:
1. **Chrome Guest Mode / Incognito** — استخدم Profile عادي مسجل دخول به
2. **منع النوافذ المنبثقة (Popup Blocker)** — اسمح للمنبثقات من `localhost:5000`
3. **متصفح غير مدعوم** — استخدم Chrome أو Edge (المطورون يختبرون بشكل أساسي على Chrome)
4. **CSP يمنع تحميل إطار Google** — راجع سطور CSP في `web/index.html` وتأكد أنها تسمح بـ `accounts.google.com` و `oauth2.googleapis.com` و `*.googleusercontent.com`

---

### ❌ الخطأ 5: خطأ `Invalid OAuth Client` من Supabase

**الرسالة**:
> `AuthException: Invalid OAuth client`

**الإصلاح**:
1. تأكد أن الـ Client ID و Secret في Supabase Providers → Google هم **Web Client ID** بالضبط وليس Android أو iOS
2. تأكد أنك لم تقم بالتبديل بين Client ID و Secret (Secret أطول عادة ويبدأ بـ `GOCSPX-`)
3. في Supabase → Authentication → Providers → Google → حذف القيم → إعادة لصقها بدقة → حفظ

---

### ❌ الخطأ 6: الفترة التجريبية انتهت ولا يسمح بالوصول بعد تسجيل الدخول

إذا ظهرت رسالة "انتهت الفترة التجريبية" فوراً بعد تسجيل الدخول الناجح بـ Google:

**التشخيص**: راجع سطور Log في Console التي تبدأ بـ `[NavigationGuard]`، يجب أن ترى `authLevel=googleOAuth`. إذا كان لا يزال `guestTrial` فقد فشل AppState في قراءة الجلسة.

**الإصلاح السريع**:
1. تأكد أن `NavigationGuard` يلتقط الحالة الجديدة: ابحث في Log عن `hasGoogleAuth=true`
2. إذا كان `isAuthLoading=true` لأكثر من 10 ثوانٍ → هناك مشكلة في تهيئة Supabase → راجع الخطأ قبل ذلك في Console

---

## 📁 الملفات ذات الصلة في الكود

| الملف | الدور في تدفق OAuth |
|-------|---------------------|
| [lib/config/environment.dart](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/lib/config/environment.dart) | إعدادات البيئة: `redirectUri`, `supabaseUrl`, `mobileRedirectScheme` |
| [lib/services/supabase_client.dart](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/lib/services/supabase_client.dart) | تهيئة عميل Supabase باستخدام URL و Anon Key من Environment |
| [lib/services/supabase_service.dart](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/lib/services/supabase_service.dart) | عمليات Supabase-specific: `signInWithGoogle`, `handleOAuthCallback` |
| [lib/services/google_auth_service.dart](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/lib/services/google_auth_service.dart) | واجهة عالية المستوى: Fallback لـ google_sign_in SDK على الموبايل، Caching للتوكنات |
| [lib/state/app_state.dart](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/lib/state/app_state.dart) | الحالة المركزية: `isAuthLoading`, `oauthSession`, `googleUser`, `signInWithGoogle()` |
| [lib/screens/navigation_guard.dart](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/lib/screens/navigation_guard.dart) | حارس المسارات: يقرر إعادة التوجيه بناءً على المستوى الحالي للمصادقة |
| [lib/screens/auth/profile_select_screen.dart](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/lib/screens/auth/profile_select_screen.dart) | الشاشة التي يظهر فيها زر Google + معالجة OAuth callback عند إعادة فتح التطبيق |
| [lib/main.dart](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/lib/main.dart) | نقطة الدخول: تشغيل Environment Diagnostics → تهيئة Supabase → runApp |
| [web/index.html](file:///c:/Users/Zakria%20Masri/Desktop/koda%20flutter/web/index.html) | CSP Headers, OAuth Meta Tags, شاشة التحميل, Fallback لـ html5-qrcode |

---

## 📚 مراجع إضافية

- [Supabase Auth with Google - Official Docs](https://supabase.com/docs/guides/auth/social-login/auth-google)
- [OAuth 2.0 for Mobile & Desktop Apps (RFC 8252 — PKCE)](https://developers.google.com/identity/protocols/oauth2/native-app)
- [Flutter Web Deployment Tips](https://docs.flutter.dev/platform-integration/web/deployment)
- [Google Sign-In SDK for Flutter (mobile fallback)](https://pub.dev/packages/google_sign_in)
- [تعديل إعدادات CSP في Flutter Web](https://docs.flutter.dev/platform-integration/web/web-resources#content-security-policy)

---

> 💡 **نصيحة أخيرة**: إذا احتجت لتشخيص تفصيلي أثناء التشغيل، افتح Console للمتصفح وابحث عن السطور التي تبدأ بـ `[GoogleAuthService]`, `[NavigationGuard]`, `[SupabaseService]`, و `StockFlow Environment Diagnostics`. هذه السطور تحتوي على تفاصيل كاملة لكل خطوة في تدفق المصادقة.
