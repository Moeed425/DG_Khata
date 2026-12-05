# DG Khata - Poori Setup Guide (Word to Word)

Ye guide beginner ke liye hai. Har step ko upar se neeche ek ek kar ke karein.

Aap ke paas 4 cheezein hain:
1. `dg_khata_project.zip`  -> GitHub ki saari files
2. `supabase_dg_khata_tables.sql` -> Supabase ka SQL code (sirf ek file)
3. `unzip.yml` + `build.yml` -> GitHub ke 2 workflow (YML) files
4. `keystore_base64.txt`  -> APK ki permanent signing key (SECRET rakhein, kisi ko na dein)

Admin Gmail (khud admin ban jayenge): amoeed021@gmail.com aur ashiqhussainpst87@gmail.com
Login sirf Google se hoga (mobile number se nahi).

---------------------------------------------------------------
## PART 1: SUPABASE (database)
---------------------------------------------------------------
1. https://supabase.com par jayein -> Sign in (GitHub ya Gmail se) -> "New project".
2. Name: DG Khata. Database password koi bhi (kahin likh lein). Region: Mumbai ya Singapore. "Create project". 2 minute intezar.
3. Left menu me "SQL Editor" -> "New query".
4. `supabase_dg_khata_tables.sql` file kholein, SAARA text copy karein, SQL Editor me paste karein, "Run" dabayein.
   "Success. No rows returned" aana chahiye. (Ye sirf EK baar chalana hai.)
5. Check: left menu "Table Editor" me 5 tables dikhni chahiye:
   dg_khata_users, dg_khata_customers, dg_khata_products, dg_khata_transactions, dg_khata_app_settings.
   "Storage" me bucket `dg-khata-images` banna chahiye.
6. Apni 2 cheezein copy karke rakh lein (baad me chahiye):
   Project Settings (gear icon) -> "API" (ya "Data API"):
   - Project URL  (jaise https://abcdxyz.supabase.co)
   - anon public key (lambi key; "anon" ya "publishable" likha hota hai)

---------------------------------------------------------------
## PART 2: GOOGLE LOGIN SET-UP
---------------------------------------------------------------
A) Google Cloud:
1. https://console.cloud.google.com -> apne Gmail se login -> upar "Select a project" -> "New Project" -> Name: DG Khata -> Create.
2. Left menu -> "APIs & Services" -> "OAuth consent screen" (ya "Google Auth Platform").
   - User type: External -> Create.
   - App name: DG Khata. Support email: apni Gmail. Developer contact email: apni Gmail. Save.
   - IMPORTANT: Sab se aakhir me "Publish App" / "In production" dabayein, warna sirf test users login kar sakenge.
3. "Credentials" -> "+ Create Credentials" -> "OAuth client ID".
   - Application type: **Web application**
   - Name: DG Khata Web
   - "Authorized redirect URIs" -> "Add URI" ->
     `https://APNA_PROJECT_REF.supabase.co/auth/v1/callback`
     (APNA_PROJECT_REF = Supabase Project URL ka pehla hissa, jaise abcdxyz)
   - Create. Ek popup aayega: **Client ID** aur **Client Secret** copy kar lein.

B) Supabase me Google on karein:
1. Supabase -> "Authentication" -> "Sign In / Providers" -> "Google".
2. Enable on karein. Client ID aur Client Secret paste karein. Save.
3. "Authentication" -> "URL Configuration" -> "Redirect URLs" -> "Add URL" ->
   `com.dgkhata.app://login-callback/`
   Save. (Ye bilkul isi tarah likhna hai, ye app me wapsi ka rasta hai.)

---------------------------------------------------------------
## PART 3: GITHUB (zip upload + APK build)
---------------------------------------------------------------
Zaroori: repository **Public** honi chahiye (auto-update aur website ke liye).

1. https://github.com -> "New repository" -> Name: dg_khata -> **Public** -> "Create repository".

2. PEHLE permission dein:
   Repo -> "Settings" -> "Actions" -> "General" -> neeche "Workflow permissions" ->
   **"Read and write permissions"** select -> Save.

3. unzip.yml banayein:
   Repo ke main page par "Add file" -> "Create new file".
   Naam ke box me ye likhein (slash ke sath):   `.github/workflows/unzip.yml`
   `unzip.yml` file kholein, SAARA text copy karke neeche ke bade box me paste karein.
   "Commit changes" -> "Commit changes".

4. Zip upload karein:
   "Add file" -> "Upload files" -> `dg_khata_project.zip` select karein (zip ko KHOLNA NAHI, jaisa hai waisa) ->
   "Commit changes".
   Phir "Actions" tab kholein: "Unzip Project" chalega (30 second). Green tick ke baad repo me saari files nazar aayengi
   (lib, pubspec.yaml, docs, tools...) aur zip khud delete ho jayegi.

5. build.yml banayein:
   "Add file" -> "Create new file" -> naam: `.github/workflows/build.yml`
   `build.yml` ka saara text paste karein -> "Commit changes".

6. Secrets daalein (3 cheezein):
   Repo -> "Settings" -> "Secrets and variables" -> "Actions" -> "New repository secret".
   a) Name: `SUPABASE_URL`        Secret: Supabase ka Project URL
   b) Name: `SUPABASE_ANON_KEY`   Secret: Supabase ki anon key
   c) Name: `KEYSTORE_BASE64`     Secret: `keystore_base64.txt` ka poora text (ek hi lambi line)
   Har ek ke baad "Add secret".

7. APK banayein:
   "Actions" tab -> left me "Build APK" -> "Run workflow" -> Version: `1.0.0` -> "Run workflow".
   8 se 12 minute lagte hain. Green tick aaye to repo ke main page par right side "Releases" me
   `DG Khata v1.0.0` hoga -> usme **dg_khata.apk**.

8. Website on karein:
   Repo -> "Settings" -> "Pages" -> "Build and deployment" -> Source: "Deploy from a branch" ->
   Branch: `main`, Folder: `/docs` -> Save.
   2 minute baad website ka link upar dikhega: https://APNA_USERNAME.github.io/dg_khata/
   Is link se koi bhi APK download kar sakta hai.

---------------------------------------------------------------
## PART 4: APP INSTALL AUR PEHLA LOGIN
---------------------------------------------------------------
1. Phone me dg_khata.apk download karke install karein ("Install unknown apps" allow).
2. App kholein -> "Sign in with Google" -> apni Gmail chunein.
3. amoeed021@gmail.com ya ashiqhussainpst87@gmail.com se login karne par Settings me "Admin Panel" nazar aayega.
4. Baaqi sab log khud register honge (Google login) aur Shopkeeper banenge.

---------------------------------------------------------------
## PART 5: NAYA VERSION (AUTO UPDATE)
---------------------------------------------------------------
1. Code me change karein (GitHub par file edit karein) ya nayi zip upload karein.
2. Actions -> Build APK -> Run workflow -> Version: `1.0.1` (pichle se bara number).
3. Release ban jati hai. Users ki app khulte hi "Update Available" popup dikhayegi.
4. Force update: Admin Panel -> App Settings -> "Minimum app version" = 1.0.1 aur "Force Update" ON -> Save.
   Purane version wale update kiye baghair popup band nahi kar sakenge.

---------------------------------------------------------------
## ADMIN PANEL (app me)
---------------------------------------------------------------
Settings -> Admin Panel:
- Users tab: saare users, switch se Block / Unblock.
- App Settings tab: Max image size (KB), Minimum app version, Force Update. (Internet zaroori)

---------------------------------------------------------------
## MASLAY AUR HAL
---------------------------------------------------------------
- Build laal (red X): Actions -> us run par click -> laal step ka text copy karke mujhe bhej dein.
- Login ke baad app wapas nahi aati: Part 2-B ka step 3 (Redirect URL) dobara check karein.
- "Access blocked" Google par: OAuth consent screen "Publish App" karein.
- Update install na ho ("package conflicts"): purani app uninstall karein (sirf pehli baar), kyunke
  signing key ab fixed hai, aage se update seedha install hogi. KEYSTORE_BASE64 ko kabhi na badlein.
- Logout karte waqt "entries upload nahi hui": internet on karein, sync hone dein, phir logout.

---------------------------------------------------------------
## ABHI SHAMIL NAHI (agle step me)
---------------------------------------------------------------
Quick Bill/POS, Easypaisa/JazzCash/Raast QR, Supplier (Dealer) Khata, Staff/Munshi access,
Splash screen animation. Baaqi saari screens aur features is zip me hain.

---------------------------------------------------------------
## POS (Quick Bill) UPDATE
---------------------------------------------------------------
1. Supabase SQL Editor me `supabase_dg_khata_pos_tables.sql` paste karke Run karein (2 nayi tables).
2. GitHub par naya `dg_khata_project.zip` upload karein (Add file > Upload files). Unzip workflow purani files ko naya kar dega.
3. Actions > Build APK > Run workflow > naya version (jaise 1.1.0).
4. Purani app par naya APK seedha install ho jati hai, purana data safe rehta hai.
