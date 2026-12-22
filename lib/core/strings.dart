class S {
  final bool km;
  const S(this.km);

  String get appName => 'OsjaVPN';
  String get tagline => km ? 'រហ័ស • សុវត្ថិភាព • រំលងឧបសគ្គ' : 'Fast • Secure • Borderless';

  String get online => km ? 'ភ្ជាប់ដំណើរការ' : 'Online';
  String get checking => km ? 'កំពុងផ្ទៀងផ្ទាត់...' : 'Checking...';
  String get retry => km ? 'ព្យាយាមម្ដងទៀត' : 'Retry';
  String get cancel => km ? 'បោះបង់' : 'Cancel';
  String get close => km ? 'បិទ' : 'Close';
  String get save => km ? 'រក្សាទុក' : 'Save';
  String get saveSuccess => km ? 'រក្សាទុកជោគជ័យ' : 'Saved successfully';
  String get loading => km ? 'កំពុងផ្ទុក...' : 'Loading...';
  String get confirm => km ? 'យល់ព្រម' : 'Confirm';
  String get delete => km ? 'លុប' : 'Delete';
  String get edit => km ? 'កែសម្រួល' : 'Edit';
  String get copy => km ? 'ចម្លង' : 'Copy';
  String get copied => km ? 'បានចម្លងទៅ Clipboard ហើយ' : 'Copied to clipboard';
  String get refresh => km ? 'ធ្វើបច្ចុប្បន្នភាព' : 'Refresh';
  String get language => km ? 'ភាសា' : 'Language';
  String get khmer => 'ខ្មែរ';
  String get english => 'English';

  // Telegram gate
  String get gateTitle => km ? 'ចូលគ្រុប Telegram សិន ទើបប្រើបាន' : 'Join Telegram Group to Continue';
  String get gateSubtitle => km
      ? 'OsjaVPN បើកដំណើរការសម្រាប់តែសមាជិកគ្រុប Telegram ប៉ុណ្ណោះ។ សូមចូលគ្រុប និងផ្ទៀងផ្ទាត់តាម Bot ដើម្បីចាក់សោកម្មវិធី។'
      : 'OsjaVPN is only available to members of our Telegram group. Join the group and verify through our bot to unlock the app.';
  String get step1Title => km ? 'ចូលគ្រុប Telegram របស់យើង' : 'Join our Telegram Group';
  String get step1Desc => km
      ? 'ចុចប៊ូតុងខាងក្រោម ដើម្បីបើកគ្រុប Telegram ហើយចុច Join Group / ចូលរួមក្នុងគ្រុប។'
      : 'Tap the button below to open our Telegram group and press Join Group.';
  String get joinGroupBtn => km ? 'ចូលគ្រុប Telegram ឥឡូវនេះ' : 'Join Telegram Group';
  String get step2Title => km ? 'ផ្ទៀងផ្ទាត់ជាមួយ Telegram Bot' : 'Verify with our Telegram Bot';
  String get step2Desc => km
      ? 'ចុច "បើក Bot ផ្ទៀងផ្ទាត់" ហើយចុច START នៅក្នុង Telegram។ កម្មវិធីនឹងបើកដំណើរការដោយស្វ័យប្រវត្តិ។'
      : 'Tap "Open Verification Bot" and press START in Telegram. The app unlocks automatically.';
  String get openBotBtn => km ? 'បើក Bot ផ្ទៀងផ្ទាត់' : 'Open Verification Bot';
  String get checkNowBtn => km ? 'ពិនិត្យឡើងវិញឥឡូវនេះ' : 'Check Membership Now';
  String get needsMembershipTitle => km ? 'អ្នកមិនទាន់ចូលគ្រុបទេ' : 'You have not joined the group yet';
  String get needsMembershipBody => km
      ? 'ប្រព័ន្ធបានផ្ទៀងផ្ទាត់គណនី Telegram របស់អ្នកហើយ ប៉ុន្តែអ្នកមិនទាន់ចូលគ្រុប។ សូមចូលគ្រុបជាមុនសិន រួចចុច "ពិនិត្យឡើងវិញឥឡូវនេះ"។'
      : 'Your Telegram account was recognized, but you are not a group member yet. Join the group first, then tap "Check Membership Now".';
  String get gateNotConfiguredTitle => km ? 'មិនទាន់ដាក់អាសយដ្ឋាន Backend' : 'Backend URL Not Configured';
  String get gateNotConfiguredBody => km
      ? 'ដើម្បីឱ្យការផ្ទៀងផ្ទាត់ Telegram ដំណើរការ សូមដាក់ URL របស់ Cloudflare Worker ខាងក្រោម (ដាក់តែម្ដង កុំបាច់ធ្វើឡើងវិញ)។'
      : 'Telegram verification requires the Cloudflare Worker URL. Enter it once below to enable verification without rebuilding.';
  String get backendUrlLabel => km ? 'អាសយដ្ឋាន Backend (Worker URL)' : 'Backend URL (Worker URL)';
  String get groupUrlLabel => km ? 'តំណគ្រុប Telegram' : 'Telegram Group URL';
  String get applyAndRetryBtn => km ? 'រក្សាទុក និងផ្ទៀងផ្ទាត់' : 'Save & Continue';
  String get advancedConfig => km ? 'ដាក់អាសយដ្ឋាន Server ផ្ទាល់ដោយដៃ' : 'Manual Server Configuration';
  String get debugPreviewBtn => km ? 'ជាប់ដំណើរមើល UI (សម្រាប់តែ Debug)' : 'Preview UI (Debug builds only)';
  String get gatePrivacyNote => km
      ? 'ប្រព័ន្ធផ្ទៀងផ្ទាត់តែការចូលគ្រុបពី Telegram Bot API ប៉ុណ្ណោះ។ យើងមិនដែលសួរយកលេខកូដបង្កប់ (OTP) របស់អ្នកទេ។'
      : 'Membership is verified solely through the official Telegram Bot API. We never ask for your Telegram OTP or password.';
  String get botOpenedHint => km
      ? 'សូមចូលទៅក្នុង Telegram ចុច START នៅក្នុង Bot ហើយកុំភ្លេចចូលគ្រុប។ កំពុងរង់ចាំលទ្ធផល...'
      : 'Go to Telegram and press START in the bot, and make sure you joined the group. Waiting for result...';
  String get openLinkError => km ? 'មិនអាចបើកតំណនេះបានទេ' : 'Unable to open link';
  String get serverError => km ? 'កំហុសបណ្ដាញ ឬ Server មិនឆ្លើយតប' : 'Network error or server unreachable';

  // Navigation
  String get homeTab => km ? 'ទំព័រដើម' : 'Home';
  String get serversTab => km ? 'ម៉ាស៊ីនបម្រើ' : 'Servers';
  String get toolsTab => km ? 'ឧបករណ៍' : 'Tools';
  String get settingsTab => km ? 'ការកំណត់' : 'Settings';

  // Home
  String get readyToConnect => km ? 'រួចរាស់តភ្ជាប់' : 'Ready to Connect';
  String get tapToConnect => km ? 'ចុចដើម្បីបើក VPN' : 'Tap to turn on VPN';
  String get connectedTitle => km ? 'ភ្ជាប់ជោគជ័យ' : 'Protected';
  String get vpnProtected => km ? 'ចរាសបណ្ដាញរបស់អ្នកកំពុងត្រូវបានការពារ' : 'Your traffic is now encrypted';
  String get connectingLabel => km ? 'កំពុងភ្ជាប់...' : 'Connecting...';
  String get disconnectingLabel => km ? 'កំពុងផ្ដាច់...' : 'Disconnecting...';
  String get selectServer => km ? 'ជ្រើសរើសម៉ាស៊ីនបម្រើ' : 'Select Server';
  String get latency => km ? 'ល្បឿនឆ្លើយតប' : 'Latency';
  String get load => km ? 'ភាគរយដំណើរការ' : 'Load';
  String get smartConnect => km ? 'ជ្រើសដោយស្វ័យប្រវត្តិ (លឿនបំផុត)' : 'Smart Connect (Fastest)';
  String get download => km ? 'ទាញយក' : 'Download';
  String get upload => km ? 'ផ្ទុកឡើង' : 'Upload';
  String get received => km ? 'បានទទួល' : 'Received';
  String get sent => km ? 'បានផ្ញើ' : 'Sent';
  String get duration => km ? 'រយៈពេលភ្ជាប់' : 'Duration';
  String get speedTest => km ? 'វាស់ល្បឿន' : 'Speed Test';
  String get pingAll => km ? 'វាស់ Ping ទាំងអស់' : 'Ping All';
  String get importConfig => km ? 'ដាក់ Config ថ្មី' : 'Import Config';
  String get publicIp => km ? 'Public IP របស់អ្នក' : 'Your Public IP';
  String get viewLogs => km ? 'មើលកំណត់ហេតុ' : 'Connection Logs';
  String get placeholderWarningTitle => km ? 'នេះជា Server គំរូ' : 'This is a sample server';
  String get placeholderWarningBody => km
      ? 'ម៉ាស៊ីនបម្រើនេះដាក់ជាគំរូសម្រាប់សាកល្បង UI។ សូមជំនួស Config ដោយ WireGuard .conf ពិតរបស់អ្នក ឬដាក់ URL បញ្ជីម៉ាស៊ីនបម្រើ ដើម្បីភ្ជាប់បានពិតប្រាកដ។'
      : 'This entry is a placeholder for UI preview. Replace it with a real WireGuard .conf profile or set a server list URL to connect for real.';
  String get enterRealConfig => km ? 'ដាក់ Config ពិតឥឡូវនេះ' : 'Enter Real Config';
  String get tryAnyway => km ? 'សាកល្បងតភ្ជាប់ទោះជាក់ស្ដែង' : 'Try Connecting Anyway';
  String get configEditorTitle => km ? 'ដាក់ / កែសម្រួល WireGuard Config' : 'Paste / Edit WireGuard Config';
  String get configNameLabel => km ? 'ឈ្មោះ Profile (ជ្រើសរើស)' : 'Profile Name (optional)';
  String get configTextHint => km
      ? 'ផ្ទុំលទ្ធផល [Interface] PrivateKey = ... ដូចជាទម្រង់របស់ WireGuard .conf'
      : 'Paste the full [Interface] ... [Peer] text from a WireGuard .conf file';
  String get invalidConfig => km
      ? 'Config មិនគ្រប់គ្រាន់។ ត្រូវមាន [Interface] (PrivateKey, Address) និង [Peer] (PublicKey, Endpoint)។'
      : 'Invalid config. Needs [Interface] (PrivateKey, Address) and [Peer] (PublicKey, Endpoint).';

  // VLESS paste-link import
  String get pasteVlessBtn => km ? 'ផ្ទុំតំណ VLESS' : 'Paste VLESS Link';
  String get pasteVlessTitle => km ? 'ដាក់ម៉ាស៊ីនបម្រើតាមតំណ VLESS' : 'Add Server by VLESS Link';
  String get pasteVlessHint => km
      ? 'ផ្ទុំតំណ vless://... (អាចដាក់ច្រើនតំណម្ដង ម្ដងមួយជួរ) ឬ Config របស់ WireGuard'
      : 'Paste vless://... link(s), one per line, or a WireGuard config';
  String get vlessInvalid => km
      ? 'តំណ VLESS មិនត្រឹមត្រូវ។ ទម្រង់ត្រូវមាន ៖ vless://UUID@អាសយដ្ឋាន:លេខPort'
      : 'Invalid VLESS link. Expected format: vless://uuid@host:port';
  String get vlessBadge => 'VLESS';
  String get vlessOnlyAndroid => km
      ? 'VLESS ដំណើរការតែលើ Android ប៉ុណ្ណោះ។ លើ iOS សូមប្រើ WireGuard .conf ជំនួស។'
      : 'VLESS runs on Android only. On iOS, use a WireGuard .conf instead.';
  String get vlessPermissionDenied => km
      ? 'សិទ្ធិ VPN ត្រូវបានបដិសេធ។ សូមព្យាយាមម្ដងទៀត ហើយចុចអនុញ្ញាត។'
      : 'VPN permission was denied. Please try again and allow access.';
  String vlessDetected(int n) => km ? 'រកឃើញតំណ VLESS ចំនួន $n' : '$n VLESS link(s) detected';
  String vlessImportedMsg(int n) => km ? 'បានដាក់តំណ VLESS ចំនួន $n ដោយជោគជ័យ' : '$n VLESS link(s) added';
  String get emptyServersTitle => km ? 'មិនទាន់មានម៉ាស៊ីនបម្រើទេ' : 'No servers yet';
  String get emptyServersBody => km
      ? 'ម៉ាស៊ីនបម្រើគំរូត្រូវបានដកចេញហើយ។ ផ្ទុំតំណ VLESS (vless://...) ពីអ្នកផ្ដល់សេវាកម្ម VPN របស់អ្នក ដើម្បីដាក់ម៉ាស៊ីនបម្រើពិត។'
      : 'The built-in sample servers were removed. Paste a VLESS link (vless://...) from your VPN provider to add a real server.';
  String get emptyServersCta => km ? 'ផ្ទុំតំណ VLESS ឥឡូវនេះ' : 'Paste VLESS Link Now';
  String get configEditorTitleVless => km ? 'កែសម្រួលតំណ VLESS' : 'Edit VLESS Link';
  String get configTextHintVless => km
      ? 'ផ្ទុំតំណ vless://UUID@អាសយដ្ឋាន:លេខPort?...'
      : 'Paste the vless://uuid@host:port?... link';
  String get connectedMsg => km ? 'ភ្ជាប់ VPN បានជោគជ័យ!' : 'VPN connected!';
  String get disconnectedMsg => km ? 'បានផ្ដាច់ VPN ហើយ' : 'VPN disconnected';
  String get importSuccess => km ? 'ដាក់ Config បានជោគជ័យ' : 'Config imported successfully';
  String get noServersMatch => km ? 'រកមិនឃើញម៉ាស៊ីនបម្រើដែលត្រូវគ្នាទេ' : 'No matching servers';

  // Servers screen
  String get searchServers => km ? 'វាយបញ្ចូលប្រទេស ឬទីក្រុង...' : 'Search country or city...';
  String get allRegions => km ? 'ទាំងអស់' : 'All';
  String get asia => km ? 'អាស៊ី' : 'Asia';
  String get europe => km ? 'អឺរ៉ុប' : 'Europe';
  String get america => km ? 'អាមេរិក' : 'America';
  String get myServers => km ? 'របស់ខ្ញុំ' : 'Mine';
  String get sortLatency => km ? 'ល្បឿនល្អបំផុត' : 'Best Ping';
  String get sortLoad => km ? 'ទម្ងន់ទាបបំផុត' : 'Lowest Load';
  String get sortName => km ? 'តាមឈ្មោះ A-Z' : 'Name A-Z';
  String get customBadge => km ? 'របស់ខ្ញុំ' : 'Custom';
  String get sampleBadge => km ? 'គំរូ' : 'Sample';
  String get loadLabel => km ? 'Load' : 'Load';

  // Tools
  String get speedTestTitle => km ? 'វាស់ល្បឿនអ៊ីនធឺណិតពិត' : 'Real Speed Test';
  String get speedTestDesc => km ? 'វាស់ល្បឿន Download និង Ping តាមបណ្ដាញបច្ចុប្បន្ន (Mbps)' : 'Measure download throughput and ping on your current connection';
  String get startSpeedTest => km ? 'ចាប់ផ្ដើមវាស់' : 'Start Speed Test';
  String get stopSpeedTest => km ? 'បញ្ឈប់ការវាស់' : 'Stop';
  String get peakSpeed => km ? 'ល្បឿនខ្ពស់បំផុត' : 'Peak';
  String get publicIpDesc => km ? 'ពិនិត្យថា Public IP របស់អ្នកផ្លាស់ប្ដូរហើយឬអ្នកក្នុងពេលភ្ជាប់ VPN' : 'Verify your IP address changes while connected to VPN';
  String get checkPublicIpBtn => km ? 'ពិនិត្យ Public IP' : 'Check Public IP';
  String get myConfigsTitle => km ? 'គម្រោងរបស់ខ្ញុំ (Custom Profiles)' : 'My Profiles (Custom Configs)';
  String get noCustomConfigs => km ? 'មិនទាន់មាន Config ដែលបានដាក់ទេ' : 'No custom configs added yet';
  String get pasteConfigBtn => km ? 'ផ្ទុំ Config ពីអក្សរ' : 'Paste Config Text';
  String get pickFileBtn => km ? 'ជ្រើសឯកសារ .conf' : 'Pick .conf File';
  String get telegramGroupTitle => km ? 'សមាជិកគ្រុប Telegram' : 'Telegram Group Membership';
  String get memberStatusOk => km ? 'សមាជិកដែលបានផ្ទៀងផ្ទាត់ ✓' : 'Verified Member ✓';
  String get openTelegramGroup => km ? 'បើកគ្រុប Telegram' : 'Open Telegram Group';
  String get recheckMembership => km ? 'ផ្ទៀងផ្ទាត់សមាជិកភាពម្ដងទៀត' : 'Re-verify Membership';
  String get logoutBtn => km ? 'ចាកចេញ / ផ្ដាច់គណនី Telegram' : 'Sign out of Gate';
  String get logoutConfirm => km ? 'តើអ្នកចង់ផ្ដាច់គណនីដែរឬទេ? អ្នកនឹងត្រូវផ្ទៀងផ្ទាត់ Telegram ឡើងវិញដើម្បីប្រើប្រាស់។' : 'Sign out of the Telegram gate? You will need to verify again to use the app.';
  String get connectionLogsTitle => km ? 'កំណត់ហេតុភ្ជាប់ (Logs)' : 'Connection Logs';
  String get clearLogs => km ? 'សម្អាត' : 'Clear';
  String get noLogs => km ? 'មិនទាន់មានកំណត់ហេតុទេ' : 'No logs yet';
  String get serverListUrl => km ? 'URL បញ្ជីម៉ាស៊ីនបម្រើខាងក្រៅ (JSON)' : 'Remote Server List URL (JSON)';
  String get serverListUrlDesc => km ? 'អាចដាក់តំណភ្ជាប់ទៅកាន់ឯកសារ JSON នៅលើ GitHub Raw ដើម្បីបច្ចុប្បន្នភាពម៉ាស៊ីនបម្រើដោយមិនបាច់ Build ឡើងវិញ' : 'Use a GitHub Raw JSON URL to update VPN servers without rebuilding the app';
  String get refreshServersBtn => km ? 'ទាញបញ្ជីម៉ាស៊ីនបម្រើពីអ៊ីនធឺណិត' : 'Fetch Online Server List';
  String get pingRunning => km ? 'កំពុងវាស់ Ping...' : 'Measuring ping...';
  String get bestServerLabel => km ? 'ល្អបំផុត' : 'Fastest';

  // Settings
  String get settingsTitle => km ? 'ការកំណត់ទូទៅ' : 'Settings';
  String get appearance => km ? 'រូបរាង និងសំឡេង' : 'Appearance & Sound';
  String get darkMode => km ? 'ផ្ទៃងងឹត (Dark Mode)' : 'Dark Mode';
  String get soundEffects => km ? 'បន្ថែមសំឡេងពេលចូលប្រើ និងភ្ជាប់' : 'Entry & Connection Sounds';
  String get soundEffectsDesc => km ? 'បើកសំឡេងពេលផ្ទៀងផ្ទាត់ចូលប្រើបាន និងពេលបើក/បិទ VPN' : 'Play a pleasant chime when unlocking the app and toggling VPN';
  String get testSoundBtn => km ? 'សាកសំឡេងចូល' : 'Test Entry Sound';
  String get smartSettings => km ? 'ភាពឆ្លាតវៃ និងល្បឿន' : 'Smart & Performance';
  String get autoConnectBest => km ? 'ជ្រើសរើសម៉ាស៊ីនបម្រើដែលលឿនបំផុតដោយស្វ័យប្រវត្តិ' : 'Automatically pick fastest server';
  String get autoConnectBestDesc => km ? 'ពេលចុច Smart Connect កម្មវិធីវាស់ Ping រួចភ្ជាប់ម៉ាស៊ីនបម្រើដែលមានចម្ងាយឆ្លើយតបទាបបំផុត' : 'Measures latency first and connects to the lowest-ping server';
  String get networkSection => km ? 'បណ្ដាញ និងប្រភពទិន្នន័យ' : 'Network & Data Sources';
  String get aboutTitle => km ? 'អំពី OsjaVPN' : 'About OsjaVPN';
  String get backendEngine => km ? 'បច្ចេកទេសវែប' : 'VPN Engine';
  String get openSourceLicenses => km ? 'អាជ្ញាបណ្ណកូដបើកចំហ' : 'Open Source Licenses';
  String get settingsSaved => km ? 'បានរក្សាទុកការកំណត់' : 'Settings saved';

  String msUnit(int ms) => km ? '$ms មិលលីវិនាទី' : '$ms ms';
}
