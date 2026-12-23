# OsjaVPN — កម្មវិធី VPN លឿន (VLESS + WireGuard) + បង្ខំចូលគ្រុប Telegram + GitHub Actions Build APK & IPA

OsjaVPN ជាគម្រោងកម្មវិធី **Flutter** សម្រាប់ **Android និង iOS** ដែលមាន UI ស្អាតទំនើប បើកប្ដូរទៅតាមភាសាខ្មែរ/English បាន បន្ថែមសំឡេងពេលចូលប្រើ និងមានប្រព័ន្ធផ្ទៀងផ្ទាត់ Telegram ពិតប្រាកដ។ កម្មវិធីគាំទ្រទាំង **តំណ VLESS (`vless://...`)** តាមរយៈ Xray core ដែលបង្កប់ក្នុងកម្មវិធី (**ទាំង Android និង iOS**) និង **WireGuard** ទាំង Android និង iOS។ វាដាក់បន្ទះដើម្បីដាក់លើ **GitHub** ឱ្យ **GitHub Actions** build APK និង IPA ដោយស្វ័យប្រវត្តិ។

---

## ១. មុខងារដែលមានក្នុងគម្រោង

- **UI ស្អាត និងផ្លាស់ប្ដូរបាន (Dark / Light Mode)** — ប្រើពណ៌ Emerald/Cyan ជាមួយ Dial ភ្ជាប់វែនប្រឡូកជាមួយចលនា និងប្រើពុម្ពអក្សរ **Noto Sans Khmer** ដែលដាក់ជាឯកសារក្នុងកម្មវិធីតែម្ដង ដូច្នេះអក្សរខ្មែរមិនខូច និងបើកភ្លាមៗដោយមិនចាំទាញពីអ៊ីនធឺណិត។
- **សមាមាត្រគ្រប់ទំហំទូរស័ព្ទ និង Tablet** — បានធ្វើតេស្តជាមួយទំហំចាប់ពី `320×568` (ទូរស័ព្ទតូចបំផុត) ដល់ `1024×768` (Tablet កែប្ដូរជា Navigation Rail) ទាំងការបង្វិលអេក្រង់ (Landscape) និងការពង្រីកអក្សរ (text scale 1.0 និង 1.3) ដោយគ្មាន RenderFlex Overflow។ គាំទ្រទាំង CPU `arm64-v8a`, `armeabi-v7a`, និង `x86_64`។
- **អ្នកប្រើទាំងអស់ត្រូវចូលគ្រុប Telegram សិន ទើបបើកប្រើបាន** —
  - ផ្ទៀងផ្ទាត់តាម **Telegram Bot API (`getChatMember`)** ពិតប្រាកដ មិនមែនជាការបើកផ្ទាំងស្អីៗទេ។
  - អ្នកប្រើមិនចាំបាច់វាយលេខ ID ដោយដៃទេ៖ គ្រាន់តែចុចចូលគ្រុប រួចចុច **បើក Bot ផ្ទៀងផ្ទាត់** និងចុច START ក្នុង Telegram ហើយកម្មវិធីបើកឱ្យប្រើដោយស្វ័យប្រវត្តិ។
  - បើអ្នកប្រើ **ចាកចេញពីគ្រុប ឬត្រូវដកចេញ (Kick)** កម្មវិធីនឹងបិទសិទ្ធិប្រើប្រាស់វិញនៅពេលផ្ទៀងផ្ទាត់ (មាន `chat_member` webhook ធ្វើបច្ចុប្បន្នភាពភ្លាមៗ)។
  - **Bot Token មិនដាក់នៅក្នុង APK/IPA ទេ** (ដាក់ក្នុង Cloudflare Worker Secrets ដែលមិនអាចឆ្លងទៅដល់អ្នកប្រើបាន)។
- **សំឡេងចូល និងសំឡេងបើក/បិទ VPN** — មានសំឡេងចូល (ពេលផ្ទៀងផ្ទាត់ចូលបាន) សំឡេង Connect និង Disconnect ប្រើជាមួយ `lowLatency` mode ដើម្បីបន្ថែមល្បឿន។ បិទ/បើក និងសាកសំឡេងបានក្នុងផ្ទាំង `ការកំណត់`។
- **Tunnel VPN ពិតប្រាកដ (VLESS + WireGuard)** —
  - **VLESS (Android + iOS)**៖ ផ្ទុំតំណ `vless://...` ភ្លាមៗ កម្មវិធីបង្កប់ **Xray core** (តាមបណ្ណាល័យ `flutter_v2ray_plus`) ក្នុងកម្មវិធីផ្ទាល់ ដូច្នេះភ្ជាប់បានពិតប្រាកដដោយមិនចាំបាច់កម្មវិធីខាងក្រៅ។ គាំទ្រ TLS, Reality, WebSocket, gRPC, XHTTP និង XTLS-Vision។ លើ iOS វាដំណើរការតាម **XrayTunnel Network Extension** (`XrayTunnel.appex`)។
  - **WireGuard**៖ Android ប្រើបណ្ណាល័យផ្លូវការរបស់ WireGuard `com.wireguard.android:tunnel` (`wireguard-go` + Android `VpnService`) ដែលដំណើរការផ្នែក native ហើយល្បឿនខ្ពស់ និងដំណើរការបន្តនៅពេលបិទផ្ទាំងកម្មវិធី។
  - iOS៖ មាន Network Extension **ពីរ** — `PacketTunnel.appex` (WireGuard ជាមួយកូដផ្លូវការរបស់ **WireGuardKit** ពី `wireguard-apple` ដែលដាក់ទាំង C/Go bridge ក្នុងគម្រោង) និង `XrayTunnel.appex` (VLESS/Xray)។ `scripts/setup_ios_extension.py` បង្កើត/កំណត់ Extension ទាំងពីរ និងទាញ XRay framework ដោយស្វ័យប្រវត្តិពេល build។
- **មុខងារផ្សេងៗច្រើន (Tools)** —
  - Smart Connect៖ ជ្រើសរើសម៉ាស៊ីនបម្រើដែលមាន Ping ទាបបំផុតដោយស្វ័យប្រវត្តិ។
  - វាស់ល្បឿនអ៊ីនធឺណិតពិត (Speed Test)៖ ទាញទិន្នន័យពិតពី `speed.cloudflare.com` ដើម្បីបង្ហាញ Mbps មធ្យម និង Peak។
  - វាស់ Ping ទាំងអស់៖ Android ប្រើ ICMP ping native ហើយ iOS ប្រើ Network RTT។
  - ពិនិត្យ Public IP៖ បង្ហាញថា IP របស់អ្នកផ្លាស់ប្ដូរហើយឬអ្នកពេលភ្ជាប់ VPN។
  - **ផ្ទុំតំណ VLESS (Paste VLESS Link)**៖ ដាក់តំណ `vless://...` មួយ ឬច្រើន (ម្ដងមួយជួរ) ក្នុងប្រអប់ផ្ទុំ កម្មវិធីចាត់ចែង និងទុកជាបញ្ជីម៉ាស៊ីនបម្រើដោយស្វ័យប្រវត្តិ។
  - Import / Edit / Delete WireGuard `.conf`៖ ទាញឯកសារ `.conf` ពីទូរស័ព្ទ ឬផ្ទុំអក្សរ (Paste) ហើយអាចកែ Config របស់ម៉ាស៊ីនបម្រើណាមួយដោយប៊ូតុងខ្ពាង (✏️)។
  - Remote Server List៖ ដាក់តំណភ្ជាប់ទៅកាន់ឯកសារ JSON នៅលើ GitHub Raw ដើម្បីផ្លាស់ប្ដូរបញ្ជីម៉ាស៊ីនបម្រើដោយមិនបាច់ Build កម្មវិធីឡើងវិញ (គាំទ្រទាំងធាតុ VLESS និង WireGuard)។
  - បញ្ជីកំណត់ហេតុភ្ជាប់ (Connection Logs) និងភាសាខ្មែរ/English ប្ដូរភ្លាមៗ។

---

## ២. ភាគចាំបាច់មុនដាក់លើ GitHub ឱ្យទទួលទាន់ APK/IPA

កូដកម្មវិធី និង GitHub Actions **ដំណើរការភ្លាមៗដោយមិនចាំបាច់ដាក់ Secret ណាមួយទេ** សម្រាប់ build APK និង unsigned IPA។
ប៉ុន្តែប្រសិនបើអ្នកចង់ឱ្យមុខងារ **ចូលគ្រុប Telegram សិនបើកបាន** ដំណើរការពិតប្រាកដលើទូរស័ព្ទ អ្នកត្រូវតែមាន URL របស់ **Cloudflare Worker** (រាយការណ៍ដំឡើងខាងក្រោមគឺឥតគិតថ្លៃ និងមិនចាំបាច់បើក Server ផ្ទាល់ខ្លួនទេ)។

> បើមិនទាន់ដាក់ Worker URL ទេ កម្មវិធីនឹងបង្ហាញផ្ទាំងចូលគ្រុប Telegram ដែរ ប៉ុន្តែនឹងសួរឱ្យដាក់ Worker URL (អ្នកអាចវាយដាក់ក្នុងទូរស័ព្ទផ្ទាល់បានម្ដង មិនបាច់ Build ឡើងវិញ)។

---

## ៣. របៀបដាក់គម្រោងនេះទៅលើ GitHub (ធ្វើតាមជំហានទាំងនេះ)

### ជម្រើសទី 1៖ ប្រើស្គ្រីបរបស់គម្រោង (រហ័សបំផុត — មានតែមួយបន្ទាត់)

១. ចូលទៅកាន់ https://github.com/new បង្កើត Repository ថ្មីឈ្មោះ `OsjaVPN` (អាចជា Private ឬ Public តាមចិត្ត) ហើយ **កុំចុចបង្កើត README/license នៅទីនោះ**។
២. បើក Terminal (Mac/Linux) ឬ Git Bash (Windows) ហើយដំណើរការ៖

```bash
cd OsjaVPN
bash scripts/push_to_github.sh https://github.com/USERNAME-របស់អ្នក/OsjaVPN.git
```

បើវាសួរលេខសម្គាល់ (Password) សូមប្រើ **Personal Access Token (PAT)** ជំនួសពាក្យសម្ងាត់ (GitHub ផ្ដាច់ Password មិនប្រើសម្រាប់ Git ទៀតទេ) ឬអ្នកអាចប្រើ GitHub Desktop ដាក់ Upload បាន។

### ជម្រើសទី 2៖ ប្រើ Git ដោយដៃផ្ទាល់

```bash
cd OsjaVPN
git init
git branch -M main
git add .
git commit -m "Initial OsjaVPN project"
git remote add origin https://github.com/USERNAME/OsjaVPN.git
git push -u origin main
```

### ទាញយក APK និង IPA

១. បន្ទាប់ពី `git push` រួច សូមចូលទៅកាន់ផ្ទាំង **Actions** នៅលើ GitHub ហើយជ្រើសយក Workflow ឈ្មោះ **`OsjaVPN Build (APK & IPA)`**។
២. រង់ចាំឱ្យ job `Build Android APKs` និង `Build iOS IPA (with Packet Tunnel)` បញ្ចប់ដំណើរការ (ជាធម្មតា 5–15 នាទី ដោយសារ iOS បង្គុំកូដ WireGuard Go bridge នៅជំហានដំបូង)។
៣. នៅផ្ទាំងបញ្ជាក់ផ្នែកក្រោមគេ (ផ្ទាំង **Artifacts**) អ្នកនឹងឃើញឯកសារ zip ពីរឈ្មោះ៖
   - `OsjaVPN-Android-APKs` — ផ្ទុំ APK 4 ប្រភេទ៖
     - `OsjaVPN-...-universal.apk` — **ដំឡើងបានលើទូរស័ព្ទ Android គ្រប់ប្រភេទ** (ទំហំធំជាងបន្តិច)
     - `OsjaVPN-...-arm64-v8a.apk` — សម្រាប់ទូរស័ព្ទទំនើបទាំងអស់ (Samsung, Xiaomi, iPhone? ទេ អានចុងក្រោយ) — ជាប្រភេទទូរស័ព្ទ Android ទំនើបភាគច្រើនបំផុត ទំហំតូចបំផុត
     - `OsjaVPN-...-armeabi-v7a.apk` — សម្រាប់ទូរស័ព្ទ Android ចាស់ (32-bit)
     - `OsjaVPN-...-x86_64.apk` — សម្រាប់ Emulator ឬឧបករណ៍ x86_64
     - `checksums-sha256.txt` — សម្រាប់ផ្ទៀងផ្ទាត់ checksum ឯកសារ
   - `OsjaVPN-iOS-IPA` — ផ្ទុំ `OsjaVPN-ios-unsigned.ipa`។

> **ល្បឿនជាងមុនសម្រាប់ទាញដោយផ្ទាល់៖** បើអ្នកបង្កើត Git Tag ឈ្មោះចាប់ផ្ដើមដោយ `v` (ឧ. `v1.0.0`) និង `git push origin v1.0.0` វា Actions នឹងបង្កើតផ្ទាំង **GitHub Releases** ឱ្យអ្នកដោយស្វ័យប្រវត្តិ ដូច្នេះអ្នកប្រើអាចទាញ APK/IPA ពីតំណភ្ជាប់ធម្មតាបានដោយមិនចាំបាច់ចូលគណនី GitHub!

---

## ៤. របៀបដំឡើងប្រព័ន្ធត្រូវចូលគ្រុប Telegram សិនបើកបាន (ពិតប្រាកដ)

យើងប្រើ **Telegram Bot** + **Cloudflare Worker (ឥតគិតថ្លៃ)** ជាអ្នកផ្ទៀងផ្ទាត់សមាជិកគ្រុប។ មិនចាំបាច់បើក VPS ឬទិញ Server ទេ។

### ជំហានទី 1៖ បង្កើត Telegram Bot

១. បើក Telegram រកគណនី **@BotFather** -> វាយ `/newbot` -> ដាក់ឈ្មោះ Bot (ឧ. `OsjaVPN Gate Bot`) និង username បញ្ចប់ដោយ `bot` (ឧ. `OsjaVPN_Official_Bot`)។
២. BotFather នឹងផ្ញើ **Token** មកឱ្យ ដូចជា `7123456789:AAH...` — **រក្សាទុកឱ្យបានល្អ កុំផ្សព្វផ្សាយដាច់ខាត**។

### ជំហានទី 2៖ បង្កើតគ្រុប Telegram និងដាក់ Bot ជា Admin

១. បង្កើតគ្រុប Telegram ថ្មី (ឧ. ឈ្មោះ `OsjaVPN Official`)។
២. បន្ថែម Bot របស់អ្នកចូលក្នុងគ្រុប ហើយទៅកាន់ **Group Info -> Administrators** ដាក់ឱ្យ Bot នោះជា **Admin** (ចាំបាច់ ដើម្បីឱ្យ `getChatMember` អាចឆែកសមាជិកបាន និងទទួលបាន event ពេលអ្នកចេញពីគ្រុប)។
៣. យកតំណភ្ជាប់ចូលគ្រុប (Invite Link) ដូចជា `https://t.me/+AbCdEf123` ឬ `https://t.me/osjavpn_official`។
៤. យក **លេខអត្តសញ្ញាណគ្រុប (`TELEGRAM_GROUP_ID`)** ដែលជាលេខផ្ទាត់ចាប់ផ្ដើមដោយ `-100...`៖
   - របៀបងាយបំផុត៖ បន្ថែម Bot ឈ្មោះ `@RawDataBot` ឬ `@get_id_bot` បណ្ដោះអាសន្នទៅក្នុងគ្រុបដើម្បីឱ្យវាបង្ហាញ `Chat ID` (ឧ. `-1002345678901`) រួចដក Bot នោះចេញវិញ ហើយទុកតែ Bot ផ្ទាល់ខ្លួនអ្នកជា Admin បន្ត។
   - ឬវាយផ្ញើសារមួយបន្ទាត់ក្នុងគ្រុប រួចបើក URL នេះក្នុង Browser (ដាក់ Token របស់អ្នកជំនួសពាក្យ `<TOKEN>`)៖
     `https://api.telegram.org/bot<TOKEN>/getUpdates` -> រកផ្នែក `"chat":{"id":-100...`។

### ជំហានទី 3៖ Deploy Cloudflare Worker (ឥតគិតថ្លៃ)

១. ដំឡើង **Node.js** (ជំនាន់ 20 ឡើងទៅ — https://nodejs.org) និងគណនី Cloudflare ឥតគិតថ្លៃ (https://dash.cloudflare.com)។
២. បើក Terminal ចូលទៅថត Worker របស់គម្រោង៖

```bash
cd OsjaVPN/backend/telegram-gate-worker

# ចូលគណនី Cloudflare (បើក Browser ឱ្យចុច Allow)
npx wrangler login

# បង្កើតឃ្លាំងទិន្នន័យ KV (សម្រាប់រក្សាលេខកូដផ្ទៀងផ្ទាត់ និងចំណង់ចាំសមាជិក)
npx wrangler kv namespace create OSJA_KV
```

៣. ពីផលវិញឆ្លើយឆ្លងនៃពាក្យបញ្ជា `kv namespace create` អ្នកនឹងទទួលបាន `id = "xxxxxxxxxxxxxxxx"` និង `preview_id`។ សូមបើកឯកសារ **`wrangler.toml`** ហើយជំនួស៖
   - `id` និង `preview_id` ជាលេខដែលទើបទទួលបាន
   - `BOT_USERNAME` ជាឈ្មោះ username Bot របស់អ្នក (ដោយមិនដាក់សញ្ញា `@` — ឧ. `"OsjaVPN_Official_Bot"`)
   - `TELEGRAM_GROUP_ID` ជាលេខគ្រុបរបស់អ្នក (ឧ. `"-1002345678901"`)
   - `TELEGRAM_GROUP_URL` ជាតំណ Invite Link របស់គ្រុប

៤. ដាក់ Secrets សម្ងាត់ទៅក្នុង Cloudflare (វាសួរបញ្ចូលតាមលំដាប់ សូម Copy/Paste ហើយចុច Enter)៖

```bash
# 1) Bot Token ពី BotFather
npx wrangler secret put TELEGRAM_BOT_TOKEN

# 2) ពាក្យសម្ងាត់ចុះហត្ថលេខា Token សម្រាប់ App (ដាក់លេខ/អក្សរចៃដន្យវែងយ៉ាងហោចណាស់ 32 តួអក្សរ)
npx wrangler secret put SESSION_SECRET

# 3) ពាក្យសម្ងាត់សម្រាប់ការពារ Webhook (អាចបង្កើតចៃដន្យ ដូចជា openssl rand -hex 24 ឬវាយលេខអក្សរច្រឡំវែងដាក់ចងចាំ)
npx wrangler secret put WEBHOOK_SECRET
```

៥. Deploy ទៅ Cloudflare៖

```bash
npx wrangler deploy
```

បន្ទាប់ពីដំណើរការជោគជ័យ វានឹងបង្ហាញអាសយដ្ឋាន Worker របស់អ្នក ដូចជា៖
`https://osjavpn-telegram-gate.ten-subdomain.workers.dev`

សូមសាកបើក `https://...workers.dev/api/health` ក្នុង Browser បើឃើញ `{"ok":true,...}` គឺជោគជ័យ។

### ជំហានទី 4៖ ភ្ជាប់ Webhook របស់ Bot ទៅកាន់ Worker

ពីថតគម្រោងធំ (`OsjaVPN/`) ដំណើរការស្គ្រីបដែលបានផ្ដល់ឱ្យរួចជាស្រេច (ប្ដូរតម្លៃ `<...>` ឱ្យគ្រប់គ្នា)៖

```bash
python3 scripts/setup_telegram_bot.py \
  --bot-token "123456789:AAH...កូដរបស់អ្នក" \
  --worker-url "https://osjavpn-telegram-gate.xxx.workers.dev" \
  --webhook-secret "WEBHOOK_SECRET-ដែលអ្នកដាក់ខាងលើ"
```

ស្គ្រីបនេះប្រើតែ Python មូលដ្ឋាន មិនចាំបាច់ `pip install` អ្វីទេ និងកំណត់ឱ្យ Bot ទទួលយកទាំង `message` និង `chat_member` (សម្រាប់បិទសិទ្ធិភ្លាមៗពេលចេញពីគ្រុប)។

### ជំហានទី 5៖ ដាក់អាសយដ្ឋាន Worker ឱ្យកម្មវិធី OsjaVPN ស្គាល់

មាន 2 វិធី (អាចជ្រើសយកមួយក្នុងចំណោមពីរនេះ)៖

**វិធីទី 1៖ ដាក់តាម GitHub Variables (បញ្ចូលជាប់ទៅក្នុង APK/IPA តែម្ដង — ណែនាំបំផុតសម្រាប់ចែកឱ្យអ្នកប្រើ)**
១. ទៅកាន់ Repository នៅលើ GitHub -> **Settings -> Secrets and variables -> Actions** -> ចុចផ្ទាំង **Variables** (កុំដាក់ក្នុង Secrets ព្រោះវាមិនសូវជាត្រូវរាយការណ៍ទេ ហើយ Variables ងាយអានឡើងវិញ)។
២. បង្កើត Variables ទាំងនេះ៖
   - `OSJA_API_BASE_URL` = `https://osjavpn-telegram-gate.xxx.workers.dev` (ដាក់ URL របស់អ្នក កុំដាក់ `/` នៅផ្នែកខាងចុងទេ)
   - `TELEGRAM_GROUP_URL` = `https://t.me/+...` (តំណចូលគ្រុបរបស់អ្នក)
   - `OSJA_SERVERS_URL` = (ជ្រើសរើស — URL ឯកសារ JSON បញ្ជីម៉ាស៊ីនបម្រើពិតរបស់អ្នក)
៣. ទៅផ្ទាំង **Actions -> OsjaVPN Build (APK & IPA) -> Run workflow** ដើម្បី Build ថ្មីដែលមានអាសយដ្ឋានទាំងនេះបញ្ចូលភ្លាមៗ។

**វិធីទី 2៖ វាយដាក់ក្នុងកម្មវិធីផ្ទាល់លើទូរស័ព្ទ (មិនបាច់ Build ឡើងវិញ)**
ពេលបើកកម្មវិធីដែលមិនទាន់ដាក់ URL វានឹងបង្ហាញប្រអប់ពណ៌លឿង **Backend URL (Worker URL)** និង **Telegram Group URL** នៅផ្ទាំងចូលគ្រុប។ សូមវាយដាក់ URL ទាំងពីរហើយចុច **រក្សាទុក និងផ្ទៀងផ្ទាត់** វានឹងរក្សាទុកក្នុងទូរស័ព្ទជាអចិន្ត្រៃយ៍ (កែប្ដូរបានគ្រប់ពេលក្នុង `ការកំណត់` -> `បណ្ដាញ និងប្រភពទិន្នន័យ`)។

### របៀបដែលអ្នកប្រើបើកប្រើកម្មវិធីបាន

១. អ្នកប្រើទាញ APK/IPA ដំឡើង ហើយបើកវា។
២. ចុចប៊ូតុង **ចូលគ្រុប Telegram ឥឡូវនេះ** ហើយចុច Join Group នៅក្នុង Telegram។
៣. ត្រឡប់មកកម្មវិធី ចុច **បើក Bot ផ្ទៀងផ្ទាត់** -> ក្នុង Bot ចុច **START**។
៤. Bot ផ្ញើសារប្រាប់ថាជោគជ័យ ហើយកម្មវិធីដែលកំពុងរង់ចាំ (ឬពេលអ្នកត្រឡប់មកវិញ) បើក UI ចម្បងដោយស្វ័យប្រវត្តិ ជាមួយ **សំឡេងចូល** ស្អាតស្រស់។

---

## ៥. ការដាក់ម៉ាស៊ីនបម្រើ VPN ពិត (សំខាន់ណាស់!)

**កំណត់ចំណាំ៖ ម៉ាស៊ីនបម្រើគំរូទាំង 12 (Sample) ត្រូវបានដកចេញពីកម្មវិធីហើយ។** ឥឡូវនេះកម្មវិធីចាប់ផ្ដើមដោយបញ្ជីទទេ ហើយអ្នកប្រើដាក់ម៉ាស៊ីនបម្រើពិតរបស់ខ្លួនដោយខ្លួនឯងតាមរយៈ **តំណ VLESS** ឬ **WireGuard config**។

- **របៀបដាក់ម៉ាស៊ីនបម្រើពិតរបស់អ្នក (មាន 3 វិធី)**៖
  1. **ផ្ទុំតំណ VLESS (និយមបំផុត — ដំណើរការទាំង Android និង iOS)**៖ បើកកម្មវិធី -> ផ្ទាំង `ម៉ាស៊ីនបម្រើ` ឬ `ឧបករណ៍` -> ចុចប៊ូតុង **ផ្ទុំតំណ VLESS** -> ផ្ទុំតំណ `vless://...` ពីអ្នកផ្ដល់ជូន VPN របស់អ្នក (អាចផ្ទុំច្រើនតំណម្ដង ម្ដងមួយជួរ) រួចចុច `រក្សាទុក`។ កម្មវិធីនឹងបង្ហាញចំនួនតំណដែលរកឃើញ ហើយបន្ថែមវាទៅបញ្ជីភ្លាមៗ បន្ទាប់មកចុចភ្ជាប់បានដោយផ្ទាល់តាម Xray core ដែលបង្កប់ក្នុងកម្មវិធី (គ្មានកម្មវិធីខាងក្រៅ)។ គាំទ្រ TLS, Reality, WebSocket, gRPC និង XTLS-Vision។ នៅលើ iOS ការភ្ជាប់ VLESS ដំណើរការតាម XrayTunnel Extension ដែលបង្កប់ក្នុងកម្មវិធី (ត្រូវការ Sign IPA ជាមួយ App Group + Network Extension ត្រឹមត្រូវ — សូមមើលផ្នែក iOS)។
  2. **Import ឯកសារ `.conf` (WireGuard — ដំណើរការទាំង Android និង iOS)**៖ បើកកម្មវិធី -> ផ្ទាំង Tools ឬ Servers -> ចុច `ជ្រើសឯកសារ .conf` ហើយជ្រើសឯកសារ config ពីអ្នកផ្ដល់ជូន VPN (WireGuard `.conf`) ឬផ្ទុំអក្សរ Config ដោយផ្ទាល់ក្នុងប្រអប់ផ្ទុំក៏បាន។
  3. **បញ្ចូលបញ្ជី Server តាមអ៊ីនធឺណិតសម្រាប់អ្នកទាំងអស់ (Owner update)**៖ ដាក់ឯកសារ JSON ដូចទម្រង់ `assets/servers.json` ទៅដាក់នៅលើ GitHub Raw (ឧ. `https://raw.githubusercontent.com/USERNAME/OsjaVPN/main/assets/servers.json`) រួចដាក់ URL នោះក្នុង GitHub Variable `OSJA_SERVERS_URL` ឬក្នុងផ្ទាំង Settings របស់កម្មវិធី។ អ្នកប្រើទាំងអស់ទទួលបានបញ្ជីម៉ាស៊ីនបម្រើថ្មីដោយមិនចាំបាច់ដាក់កម្មវិធីថ្មីទៀតទេ! ធាតុ VLESS ក្នុងបញ្ជីអាចសរសេរជាទម្រង់ខាងក្រោម៖

```json
[
  {
    "id": "vless-sg-1",
    "country": "Singapore VLESS",
    "countryCode": "SG",
    "flag": "🇸🇬",
    "city": "Singapore 01",
    "region": "asia",
    "protocol": "vless",
    "config": "vless://UUID@example.com:443?encryption=none&security=tls&sni=example.com&type=ws&path=%2Fpath#ឈ្មោះម៉ាស៊ីនបម្រើ"
  }
]
```

  (បើមិនដាក់ `"protocol": "vless"` ទេ កម្មវិធីក៏អាចសម្គាល់បានដោយស្វ័យប្រវត្តិពី `vless://` នៅដើម config ដែរ។ ធាតុ WireGuard រក្សាទម្រង់ដូចដើម។)

- **របៀបទទួលបានតំណ VLESS ផ្ទាល់ខ្លួនរបស់អ្នក**៖ តំណ VLESS បានមកពីអ្នកផ្ដល់ជូន VPN ដែលប្រើ Xray/V2Ray (ជាទូទៅគេចែកជាតំណ `vless://...` ក្នុង Telegram ឬក្នុងគណនីអ្នកប្រើ) ឬបើអ្នកគ្រប់គ្រង Server ផ្ទាល់ខ្លួន អាចដំឡើង Xray-core លើ VPS ហើយបង្កើតតំណសម្រាប់អ្នកប្រើ។
- **របៀបទទួលបាន WireGuard `.conf` ផ្ទាល់ខ្លួនរបស់អ្នក**៖ អ្នកអាចជួល VPS (ឧ. DigitalOcean, Vultr, Hetzner) ហើយដំឡើង WireGuard សាមញ្ញដូចជា `wg-easy` (មានផ្ទាំងគ្រប់គ្រង Web និងបង្កើត `.conf` ភ្លាមៗ) ឬទាញយក config ពីសេវាកម្ម VPN ដែលគាំទ្រ WireGuard។

---

## ៦. ការដំឡើង APK និង IPA នៅលើទូរស័ព្ទពិត

### Android (APK)
1. បើកឯកសារ zip `OsjaVPN-Android-APKs` ហើយជ្រើសយក `arm64-v8a` (សម្រាប់ទូរស័ព្ទទំនើប 99% បំផុត) ឬ `universal` (បើមិនប្រាកដ CPU)។
2. ផ្ញើឯកសារ `.apk` ទៅទូរស័ព្ទ ហើយចុចដំឡើង។ បើទូរស័ព្ទដាក់បារ្មូល "Install unknown apps" សូមអនុញ្ញាតឱ្យដំឡើងពី Browser ឬកម្មវិធី Files។
3. នៅពេលចុចបើក VPN លើកដំបូង Android នឹងផ្ញើផ្ទាំងសួរសិទ្ធិភ្ជាប់ VPN របស់ប្រព័ន្ធ (Connection request) សូមចុច **OK / អនុញ្ញាត**។

> **ការដាក់ឈ្មោះស្នាម (Signing) របស់ APK៖**
> ដើម្បីឱ្យអ្នកដែលមិនប្រើ GitHub secrets អាចដំឡើងឯកសារ build បានភ្លាមៗ គម្រោងនេះដាក់ស្នាមដោយ debug key ជាមូលដ្ឋាន។ វាអាចដំឡើងបានធម្មតា ប៉ុន្តែ **មិនអាចដាក់លើ Google Play Store បានទេ**។
> បើអ្នកមាន Key ពិតសម្រាប់ផលិតផល សូមបង្កើត Keystore រួចដាក់ GitHub Secrets 4 ខាងក្រោម (បន្ទាប់ពីដាក់ហើយ កម្មវិធីនឹងប្ដូរមកដាក់ស្នាមដោយ Key ពិតរបស់អ្នកដោយស្វ័យប្រវត្តិ ហើយអ្នកដែលដំឡើងជំនាន់ចាស់អាច Update បន្តបានដោយមិនបាច់លុបកម្មវិធីចាស់)៖
> - `ANDROID_KEYSTORE_BASE64` (កូដ base64 របស់ឯកសារ `.jks` ទទួលបានពីពាក្យបញ្ជា `base64 -w 0 release.keystore.jks`)
> - `KEYSTORE_PASSWORD`
> - `KEY_ALIAS`
> - `KEY_PASSWORD`
>
> បញ្ជាបង្កើត `.jks` ថ្មី៖ `keytool -genkeypair -v -keystore release.keystore.jks -alias osja -keyalg RSA -keysize 2048 -validity 10000`

### iOS (IPA) — អ្វីដែលត្រូវដឹងច្បាស់លាស់ (Apple មិនអនុញ្ញាតឱ្យដំឡើង IPA ដូច APK ទេ)

GitHub Actions បង្កើតឯកសារ **`OsjaVPN-ios-unsigned.ipa`** សម្រាប់អ្នកដោយឥតគិតថ្លៃហើយគ្មានទារប្រាក់ទិញ Apple Developer មុនសិនទេ។ ប៉ុន្តែដើម្បីឱ្យវាដំណើរការលើ iPhone ពិត អ្នកត្រូវ **ដាក់ស្នាម (Sign)** ឯកសារ IPA នោះជាមួយគណនី Apple របស់អ្នកជាមុនសិន៖

- **ជម្រើសសម្រាប់សាកល្បង (Free Apple ID)**៖ ប្រើកម្មវិធីដូចជា **Sideloadly** ឬ **AltStore** ដើម្បីដាក់ស្នាម និងដំឡើងលើទូរស័ព្ទ។
  ⚠️ **ចំណាំសំខាន់៖** គណនី Apple ID ដែលមិនបានជាវអាចមិនអនុញ្ញាតឱ្យដំណើរការមុខងារ **Network Extension (Packet Tunnel VPN)** បានទេ (អាចដំឡើងកម្មវិធីបាន ប៉ុន្តែពេលចុចភ្ជាប់ VPN វានឹងទារសិទ្ធិ/បរាជ័យដោយសារ Entitlement)។ ហើយគណនីឥតគិតថ្លៃត្រូវដាក់ស្នាមថ្មីរាល់ 7 ថ្ងៃ។
- **សម្រាប់ដំណើរការពិតប្រាកដ និងចែកឱ្យអ្នកប្រើជាទូទៅ៖** អ្នកត្រូវមានគណនី **Apple Developer Program (99 ដុល្លារ/ឆ្នាំ)** ហើយបើកសមត្ថភាព **Network Extensions (`packet-tunnel-provider`)** និង **App Groups (`group.com.osjavpn.app`)** នៅលើ App ID ទាំងបី៖
  - `com.osjavpn.app` (កម្មវិធីធំ)
  - `com.osjavpn.app.PacketTunnel` (ផ្នែក Tunnel Extension — WireGuard)
  - `com.osjavpn.app.XrayTunnel` (ផ្នែក Tunnel Extension — VLESS/Xray)
  បន្ទាប់មកយក `.mobileprovision` និង `.p12` ទាំងអស់ទៅដាក់ស្នាមឯកសារ `OsjaVPN-ios-unsigned.ipa` តាមឧបករណ៍ដូចជា **fastlane resign / iResign / Xcode Organizer / Sideloadly (ជ្រើស Team ជាផ្នែក Developer)** ឬ Ad Hoc distribution សម្រាប់ឧបករណ៍ដែលបានដាក់ UDID។
- បើអ្នកដាក់ `IOS_BUNDLE_ID` ផ្សេងក្នុង workflow សូមកំណត់ថា App Group ក្នុង entitlements ត្រូវផ្ទាប់ជាមួយគ្នា (`scripts/setup_ios_extension.py` ផ្លាស់ប្ដូរ Bundle ID និង App Group ឱ្យដោយស្វ័យប្រវត្តិពេល build រួមទាំងទាញ **XRay.xcframework** សម្រាប់ Extension VLESS ដោយស្វ័យប្រវត្តិផងដែរ)។

---

## ៧. របៀប Build ផ្ទាល់លើឧបករណ៍ផ្ទាល់ខ្លួន (ជ្រើសរើស)

ត្រូវការ **Flutter 3.50.4 (stable)** និង JDK 17 សម្រាប់ Android។

```bash
flutter pub get

# ធ្វើតេស្តកូដ និងការផ្ទៀងផ្ទាត់
flutter analyze
flutter test

# Build Android APK (បញ្ចូល URL របស់អ្នកដោយផ្ទាល់)
flutter build apk --release \
  --dart-define=OSJA_API_BASE_URL=https://osjavpn-telegram-gate.xxx.workers.dev \
  --dart-define=TELEGRAM_GROUP_URL=https://t.me/your_group

# Build APK ដាច់តាម CPU ដើម្បីឱ្យទំហំតូចបំផុត
flutter build apk --release --split-per-abi

# Build iOS (លើ macOS មាន Xcode និង Go ប៉ុណ្ណោះ)
# ស្គ្រីបនេះភ្ជាប់ PacketTunnel target ក្នុង Xcode project (ដំណើរការបានច្រើនដងដោយមិនខូច)
python3 scripts/setup_ios_extension.py --bundle-id com.osjavpn.app   # បង្កើត/កំណត់ Extension ទាំងពីរ + ទាញ XRay.xcframework

# Build xcarchive ដែលមិនទាន់ដាក់ស្នាម
flutter build ipa --no-codesign --release
# xcarchive នឹងនៅថត build/ios/archive/Runner.xcarchive
```

---

## ៨. ភាពលឿន និងភាពស្រួលដាក់បើកប្រើ

- **បើកកម្មវិធីរហ័ស៖** ផ្ទាំង Splash បង្ហាញភ្លាមៗ ហើយការផ្ទៀងផ្ទាត់ Token និងផ្ទុកម៉ាស៊ីនបម្រើធ្វើនៅ background ដោយមិនបិទផ្ទាំងរង់ចាំ។
- **ប្ដូរផ្ទាំង (Tabs) រហ័ស៖** ប្រើ `IndexedStack` ដូច្នេះផ្ទាំងដែលអ្នកធ្លាប់បើករួចនៅគាំងទីកន្លែងដដែល មិនបាច់ផ្ទុកឡើងវិញរាល់ដងជ្រើស។
- **ចលនាអេក្រង់មិនធ្វើឱ្យយឺត៖** Dial ភ្ជាប់វែនប្រឡូកគាំងនៅក្នុង `RepaintBoundary` មានអាន់ខាងក្រៅតែមួយគត់ មិនរារាំងការគូសផ្ទាំងទាំងមូលឡើងវិញរាល់ frame ទេ។
- **លេខរាយការណ៍តាមពេលជាក់ស្ដែង៖** គ្រាន់តែភ្ជាប់ polling រាល់ 1 វិនាទី ពេល VPN ភ្ជាប់សកម្មតែប៉ុណ្ណោះ — ពេលមិនភ្ជាប់គ្មាន timer ប្រើប្រាស់ CPU សល់ទាំងស្រុង។

---

## ៩. តម្រូវការដោះស្រាយបញ្ហាញឹកញាប់ (FAQ)

**សួរ៖ បើក Bot ផ្ទៀងផ្ទាត់ ហើយ Bot ប្រាប់ថា "មានបញ្ហាក្នុងការផ្ទៀងផ្ទាត់គ្រុប"?**
ឆ្លើយ៖ អ្នកមិនទាន់ដាក់ Bot ឱ្យជា **Admin** ក្នុងគ្រុប ឬលេខ `TELEGRAM_GROUP_ID` មិនត្រឹមត្រូវ។ ដាក់ Bot ជា Admin ហើយពិនិត្យ `wrangler.toml` -> ដាក់លេខគ្រុប រួចដំណើរការ `npx wrangler deploy` ម្ដងទៀត។

**សួរ៖ អ្នកប្រើបានចុច START ក្នុង Bot ហើយ ប៉ុន្តែកម្មវិធីមិនបើកទេ?**
ឆ្លើយ៖ ពិនិត្យថា Webhook ភ្ជាប់ហើយដោយបើក `https://api.telegram.org/bot<TOKEN>/getWebhookInfo` មើលផ្នែក `url` ត្រូវជា `...workers.dev/webhook/telegram` និង `last_error_message` មិនមានកំហុស។ បើ Webhook មិនទាន់ដាក់ សូមដំណើរការស្គ្រីប `python3 scripts/setup_telegram_bot.py` នៅជំហានទី 4។ ឬចុចប៊ូតុង **"ពិនិត្យឡើងវិញឥឡូវនេះ"** ក្នុងកម្មវិធី។

**សួរ៖ APK ភ្ជាប់ជោគជ័យ ប៉ុន្តែអ្នកប្រើទាញទិន្នន័យមិនបាន?**
ឆ្លើយ៖ ពិនិត្យថា (១) តំណ VLESS ឬ Config WireGuard ដែលផ្ទុំចូលនៅតែមានសុពលភាព (សាកល្បងបើកលើកម្មវិធីផ្លូវការដូចជា v2rayNG ឬ WireGuard ផ្លូវការមើល)។ លើ iOS ការភ្ជាប់ VLESS ត្រូវការ IPA ដែលបាន Sign ជាមួយសិទ្ធិ Network Extension + App Group ត្រឹមត្រូវ (សូមមើលផ្នែក iOS)។

**សួរ៖ ម៉ាស៊ីនបម្រើក្នុងកម្មវិធីមិនមានតំបន់របស់ខ្ញុំ?**
ឆ្លើយ៖ ផ្ទុំតំណ VLESS របស់តំបន់នោះចូលដោយផ្ទាល់ ឬបង្កើតឯកសារ JSON ផ្ទាល់ខ្លួន (គាំទ្រទាំងធាតុ VLESS និង WireGuard) ហើយដាក់ក្នុង GitHub Raw រួចដាក់តំណភ្ជាប់នោះក្នុង Settings ឬ Variable `OSJA_SERVERS_URL`។

---

## អាជ្ញាបណ្ណ

គម្រោងប្រើបណ្ណាល័យកូដបើកចំហដូចខាងក្រោម៖ **flutter_v2ray_plus** (MIT) ដែលបង្កប់ **Xray core** (Mozilla Public License 2.0) សម្រាប់ tunnel VLESS លើ Android និង **XRay.xcframework** សម្រាប់ iOS; **Tun2SocksKit** (MIT, ដោយ Ebrahim Tahernejad រួមទាំង HevSocks5Tunnel) សម្រាប់ Route TUN លើ iOS; បណ្ណាល័យរបស់ WireGuard (`wireguard-android` tunnel library នៅក្រោម Apache-2.0 និងកូដ `WireGuardKit`/`WireGuardKitGo` នៅក្នុង `ios/PacketTunnel/` ដែលយកពី `wireguard-apple` commit `2fec12a6e1f6e3460b6ee483aa00ad29cddadab1` នៅក្រោម MIT License — ឯកសារអាជ្ញាបណ្ណដើមនៅថត `ios/PacketTunnel/Vendor/LICENSE-WireGuard.txt`) និងពុម្ពអក្សរពី Noto Sans Khmer ក្រោម SIL OFL មានឯកសារ `assets/fonts/OFL.txt`)។
