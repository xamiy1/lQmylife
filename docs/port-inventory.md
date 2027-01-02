# xamyday port inventory

Generated from life-app/index.html (commit 0fe9f64). Every JS function and every page id is listed so none is silently dropped.
Status column is filled in as each item is ported to Dart. Items marked TODO are NOT yet ported.

## Dart port status (flutter-xamyday/)

Legend: DONE = ported with the same behavior as the web code I read; PARTIAL = listed parts done, rest TODO; TODO = not started.

| page id | status | notes |
|---|---|---|
| tasks | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |
| habits | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |
| notes | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |
| goals | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |
| water | PARTIAL | intake add (ml or L), today's log with delete, daily goal 250–10000 ml with 24h lock, extra-reward units (10 pts per full 500 ml above goal), completion dialog (achievement 50 pts or normal 20 pts), reversal on delete, rollback if the points update fails. Points use the wallet in lib/core/rewards.dart. Web has no 7-day water display (not applicable). |
| sleep | PARTIAL | today's hours (0.5–24), 7-day bar chart and recorded average, sleep target 4–12 (default 8). Section points from the web's getSectionPoints (line 1171) not yet in the Dart app |
| home | PARTIAL | web layout: hero (status, date, greeting, task ring, today index, totals for tasks, habits, goals, notes), seven control-panel cards (life organizing, health, study, notes, goals, reports and files, project lab) that open their pages, progress levels with four bars, insight line, footer. The health card shows waterDaily ml, not the web's legacy DB.water cup counter (the web's card reads a field its water page no longer writes). Sleep and exercise cards removed, as the web home has none. Not run on a device yet. Hero date follows the date-format setting (web arDate: auto = long form with two-digit day; dmy/mdy/ymd = numeric). |
| account | PARTIAL | username (saved locally), sign-in status, sync status and sync now, password reset email (Cloud.sendPasswordReset), reset data, logout (keeps local data). Profile fields done: display name (required), job, education (web's seven options), bio (max 240), stored in db.profile; days since joining (db.firstSeen, set on first launch) and total app time. TODO: local profile switch (guest profiles, see the auth row); Firebase display-name update not possible offline |
| settings | PARTIAL | language, dark mode, general (country, region, health day start, water unit), completion behaviour (lifeCompletionMode, lifeNormalPoints), levels and points summary, backup export and import in the web's mylife-backup format (schemaVersion 1, 25 MB limit, pre-restore copy, auth kept). Sounds, animations and quality profile are browser-only and excluded. TODO: CI verification of the file_selector and path_provider backup flow on device Table style (default, striped, bordered; web settings 'Table style', applied to the reports daily table: web CSS for striped and bordered). Time analytics in the levels card (total, this week, time-earned points; web updateLevels). Not yet: week start, date format, task view, appearance, section visibility (not in this batch). Added: week start (used by FitLife weeks), date format (mdy, ymd; auto keeps the Dart DD/MM/YYYY output, the web's auto follows the locale, not done), task view (compact applied to every life list row; grid has no effect on the life lists, because the web's grid CSS targets other list ids). Still not ported: application clock (12/24 hour, timezone, hour and minute adjustment), appearance (accent, title colour, gloss, font size, radius, auto dark), section visibility. Appearance added: 21 accents with web names (primary p1, dark withL 68; secondary p2), font size (13/15/17px base as a text scale), rounded corners (10/20/26px on cards). Not ported: title accent, gloss. Clock and section visibility still not ported. Clock added: usePhoneTime, 12/24 h, hour/minute adjustment (±999 h, ±59 min), IANA time zone via the timezone package, country list (CLDR names) and region; greeting, app-bar clock and preview follow getDisplayNow. Sections card: toggles per web SECTIONS, drawer and navigation gated (hidden page opens Home). Title colour, animations on/off applied; gloss and animation speed stored but not drawn. Sounds and quality profile excluded (browser-only). Final pass: gloss is stored only, as on the web (no CSS reads --gloss, checked). Animation speed is not applied: the web sets CSS transition durations, and Dart Material widgets have fixed durations; animations off removes page transitions and ripples. The picker starts on 'Device time' (empty zone), which shows the same time as the device zone would; the device zone name is not read (flutter_timezone 2.x breaks the Android build on a Kotlin/Java JVM target mismatch, so it was removed). Drawer is grouped by section in the web's order with headers and is gated; it keeps every Dart page in the list (the web shows only section entry pages, but the Dart dashboards have no sub-links yet). Load rule added to normalizeDb (web data load): section 3 removed, section 4 brings section 10. The settings toggle itself does not add 10, as on the web. |
| life-organizing | PARTIAL | overview from the web's final routes['life-organizing'] (life-app/index.html 4632): task progress, six stats, task status, top 3 upcoming dated tasks, top 3 recent notes. Web's high-priority count is always 0 because PRIORITY_KEYS does not match 'high'; the port copies that on purpose and is commented. Not verified on device. Buttons added: tasks (with the ➕ prefix), notes, habits and goals, as in the web. |
| habits | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |
| health-dashboard | DONE | Verified against web 4858: water ring and today's indicators (sleep, exercise entries, latest weight, active plans, completed weeks from completedWeeks, health achievements from sourceType health-* or fitness-plan), seven-day water bars, footer |
| health-fitlife | DONE | Verified against web 4980–5004 (today tab, scheduled-date rule, toast strings), 4913 checkPlanWeek (calendar week, rest days ignored, startDate respected, 100/70 pts and achievement book), 2642 progress, 2605 openPlanEditor (Saturday and chest defaults, 7-day end date, unshift on new, toasts), 2620–2636 editor markup (day chips with counts, category chips, exercise select, sets/reps/rest, add, remove). Day icons added (moon, sun, calendar). Category icons are empty in the web and not rendered. |
| health-exdb | DONE | Verified against web 2559 and showExDetail: 26 exercises both languages, all/category chips with counts, search on name, muscles and desc, card with name, difficulty badge, muscles · equipment, description, tip; tap opens detail with the same fields |
| health-weekly-plans | DONE | Verified against web 4908 planTemplates and health-weekly-plans: 120 templates, search, level and category filters, preview and customise as a draft copy with 'Custom:' name |
| (merged into the rows above) | — | today's exercise add/delete/search with the web's fixed seven types in a dropdown (same labels in both languages); weight add 20–300 kg, delete, last change, one-decimal display, recent trend chart (last 8 readings, web's scaling). TODO: none listed for these two pages |
| health-water, health-sleep | DONE | Water (web 4816 and override 4942–4975): add (1–10000 ml), today's log newest first, delete with point reversal, goal 250–10000 ml with 24h lock and unlock time, extra-water removal keeping rewards, completion dialog. Sleep (web 5008): prefilled inputs, 0.5–24 h validation, 7-day average and bars, target 4–12 h. Section points belong to the levels section (getLevel at 3959), not health. |
| study-dashboard | PARTIAL | web layout: progress hero (ring, done/total, remaining, today, last 7 days, weekly sessions), four metrics (subjects, saved grades, grade average, all sessions), five recent sessions, tips card (section 5). CI builds it; not yet run on a device. Web links to the other study pages: not copied (the drawer does that) |
| study-timer | PARTIAL | countdown (number input 1–1440 min, presets 15/25/45/60) and count up; timer keeps running across pages (global controller); pause and finish save sessions of 5 s or more; 'Stop?' confirm when switching modes while running; rotating study tips every 15 s; shape choice (5 options, approximated with Flutter shapes). Alarm on finish is the system alert plus haptics. NOT ported: the web's custom alarm tones, running tick sounds and their settings (browser audio, excluded from the earlier settings scope). |
| study-tasks | PARTIAL | search; filter dialog (status, priority, subject); add dialog with subject suggestions, due date picker, priority, customize section (estimate 1–1440, difficulty, type, notes, important); done toggle with completion time; edit (title, subject, due with format check); delete with confirm; subject list capped at 100. |
| study-grades | PARTIAL | grade calculator with the web's three modes, tab labels and hints; records form (subject, exam, score, total; subject and exam required) and list with delete; new subjects added to the subject list. Web title shows the raw key 'grade_calculator' (missing translation); Dart shows 'حاسبة الدرجات' / 'Grade calculator' instead. |
| study-chemistry-lab, study-physics-space | PARTIAL | placeholder pages with the web's titles, headings and descriptions, shown as 'قيد التطوير · تُطلق قريباً' / 'In development · Launching soon'. Not functional, as in the web |
| calc | DONE | calculator_page.dart ports the web's three modes: basic (± sign toggle, √, ², %, long-press delete), scientific (DEG/RAD/GRAD, sin/cos/tan and inverses, ln, log, √, ∛, |x|, 1/x, π, e, x², x³, xʸ, n!, 10ˣ, eˣ), and the 12-category converter with live conversion and swap. Electrical solver (V, I, R, P) included. Info card for each mode. Sounds are browser-only and not ported. Not run on a device. |
| pdf-reader, pdf-library | TODO | |
| html-playground, html-projects | PARTIAL | three-tab editor (HTML, CSS, JS) with auto-save, preview in a WebView (webview_flutter), save up to 50 projects, open, delete, delete all, new project, export to a standalone .html file, import an .html file (splits style and script, same rules as the web). Not ported: the fullscreen button (the web only shows a 'preview disabled' message). No tips card: the web's HTML pages do not call tipsCardHTML (only sections 1, 2, 4 and 5 do), and the 'tips' page id has no route in the web, so Dart matches. |
| reports | PARTIAL | Verified against web routes.reports (2650): periods 7, 30, 90, all, custom (date pickers, swapped if reversed); summary with six stats including app usage time; comparison with the previous period of the same length (not for all); activity chart sampled to 31 points; life and health sections; daily details table sampled to 90 rows; web note and legacy-task count; PDF export (lib/core/report_pdf.dart, shared with the screen; fonts bundled in assets/fonts, so it works offline). Usage time is recorded by lib/core/usage.dart (foreground seconds, per local day, saved locally without a cloud push). Differences: water in ml (the web reads legacy cups); negative usage change shown with a minus sign (the web drops it); quality-profile extras excluded. Table style setting belongs to Settings. Daily table follows the Table style setting. Usage points are credited by usage.dart (5 points per 10 active minutes, once per milestone). App time points: 5 points per 10 active minutes, credited once per milestone (usage.dart, web interval tick; stored in db usageSeconds and usageXpMilestones).
| contact-vault | PARTIAL | Verified against web Linkbook (life-app Linkbook section, ~4268–4398). Done: sign-in gate with the web's messages, list sorted by name, search on name, phone, email, company, notes; add and edit dialog with the web's validation (name plus phone or email, phone at least 5 digits), dialog stays open on save failure, save status; delete with confirmation and status; card shows name, phone, email, company, notes; vCard import (parser ported from parseVcf, duplicate phone numbers skipped, all-duplicate message) and vCard export (MyLifePro_Linkbook.vcf, shared through the system share sheet). OPEN: device contacts picker (web uses navigator.contacts where available). It needs READ_CONTACTS in the Android project; not added. Import from phone uses the VCF file path, which is the web's fallback.
| media | DONE | the web's six-slide presentation with the same texts in both languages, advancing every 5 s with a 650 ms fade, and the 'coming soon' line. |
| achievements / levels | PARTIAL | 6 badges (same thresholds as the web), streak, level (threshold round(1000·1.2^(n-1)), max 20), points balance, achievement book (life achievements from water and life helper). TODO: web life list page (completeLife dialog) |
| pdf-reader, pdf-library | PARTIAL | upload (25 MB limit), library with search, total count, open and delete (file bytes in app documents via path_provider; metadata in db.pdfs), reader with page navigation, zoom 0.5–3 in 0.2 steps, fit, last page saved. Rendering uses pdfx and file pick uses file_selector (file_picker was rejected by CI: compiled against Android API 34, while flutter_plugin_android_lifecycle needs API 36+). TODO: CI verification of the packages, web's 'page' label is 'Next' (bug), not copied. Web stores files in IndexedDB. |
| auth: Google login, guest profile picker | PARTIAL | Local-first decision (user): the app opens to Home without sign-in and keeps all data on the device; cloudSyncEnabled = false (app_state.dart) means no session is restored and nothing is pushed or pulled. Sign-in is linked later; set cloudSyncEnabled to true to re-enable. Dart app now signs in with Supabase (Supabase project xamiy, email/password and Google via the browser; Google provider configured in Supabase). Google redirects to xamyday://auth-callback (MainActivity channel xamyday/auth; the CI manifest step adds the intent filter). Guest profile picker: browser-only (it scans this browser's localStorage for other saved profiles, which a phone app cannot do); excluded like sounds and the quality profile. The web app stays on Firebase (different accounts and data; not migrated) |
| ads | REMOVED | decision: no ads in the Flutter version |

Sync (Dart app only): Supabase Auth and PostgREST via REST (dart:io). Tables mylife_user_data (doc jsonb, merged with RPC mylife_merge_user_data), mylife_contact_vault (Linkbook), mylife_reward_claims and RPC mylife_apply_wallet_tx (locked wallet write, retried on conflict). Row-level security on each table. The project also holds tables of another app (user_data, profiles, ...), which are not touched. Sign-in pulls the cloud copy when it exists (same as the web restore); otherwise local data is pushed. Keys the Dart app does not know are kept. Firestore data of the old Firebase build is not migrated.

## Pages (27)
| page id | status |
|---|---|
| calc | DONE |
| contact-vault | PARTIAL | see the row above |
| goals | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |
| habits | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |
| health-dashboard | DONE | Verified against web 4858: water ring and today's indicators (sleep, exercise entries, latest weight, active plans, completed weeks from completedWeeks, health achievements from sourceType health-* or fitness-plan), seven-day water bars, footer |
| health-exdb | DONE | Verified against web 2559 and showExDetail: 26 exercises both languages, all/category chips with counts, search on name, muscles and desc, card with name, difficulty badge, muscles · equipment, description, tip; tap opens detail with the same fields |
| health-exercise | DONE | Landing replaces the old exercise log (web 4906): search, add, all/active/paused filter cycle, plan edit, pause/activate (flips only `active`), progress, today and weekly shortcuts |
| health-sleep | DONE | See the combined row above. Section points belong to the levels section (getLevel at 3959), not health. |
| health-water | DONE | See the combined row above |
| health-weekly-plans | DONE | Verified against web 4908 planTemplates and health-weekly-plans: 120 templates, search, level and category filters, preview and customise as a draft copy with 'Custom:' name |
| health-weight | DONE | Verified against web 5031: latest and change cards (change = round(last-prev,1), '+' only when positive, '—' with fewer than two readings), 20–300 kg validation, history newest first with date and note, delete with confirmation, trend bars (last 8, web scaling) |
| home | TODO |
| html-playground | PARTIAL |
| html-projects | PARTIAL |
| life-organizing | PARTIAL | see the table above Buttons added: tasks (with the ➕ prefix), notes, habits and goals, as in the web. |
| notes | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |
| pdf-library | PARTIAL | same as the pdf-reader row (41). Web tips card (shared section 7 tips, web line 1021) added at the bottom of the library in pdf_page.dart. Library subtitle shows size and date (fitShortDate). Not verified on device |
| pdf-reader | PARTIAL | same as the pdf-reader row (41). Web tips card (shared section 7 tips) added at the bottom of the reader. Not verified on device |
| reports | PARTIAL | Verified against web routes.reports (2650): periods 7, 30, 90, all, custom (date pickers, swapped if reversed); summary with six stats including app usage time; comparison with the previous period of the same length (not for all); activity chart sampled to 31 points; life and health sections; daily details table sampled to 90 rows; web note and legacy-task count; PDF export (lib/core/report_pdf.dart, shared with the screen; fonts bundled in assets/fonts, so it works offline). Usage time is recorded by lib/core/usage.dart (foreground seconds, per local day, saved locally without a cloud push). Differences: water in ml (the web reads legacy cups); negative usage change shown with a minus sign (the web drops it); quality-profile extras excluded. Table style setting belongs to Settings. Daily table follows the Table style setting. Usage points are credited by usage.dart (5 points per 10 active minutes, once per milestone). App time points: 5 per 10 active minutes (usage.dart).
| settings | PARTIAL | see the table above Added: week start (used by FitLife weeks), date format (mdy, ymd; auto keeps the Dart DD/MM/YYYY output, the web's auto follows the locale, not done), task view (compact applied to every life list row; grid has no effect on the life lists, because the web's grid CSS targets other list ids). Still not ported: application clock (12/24 hour, timezone, hour and minute adjustment), appearance (accent, title colour, gloss, font size, radius, auto dark), section visibility. Appearance added: 21 accents with web names (primary p1, dark withL 68; secondary p2), font size (13/15/17px base as a text scale), rounded corners (10/20/26px on cards). Not ported: title accent, gloss. Clock and section visibility still not ported. Clock added: usePhoneTime, 12/24 h, hour/minute adjustment (±999 h, ±59 min), IANA time zone via the timezone package, country list (CLDR names) and region; greeting, app-bar clock and preview follow getDisplayNow. Sections card: toggles per web SECTIONS, drawer and navigation gated (hidden page opens Home). Title colour, animations on/off applied; gloss and animation speed stored but not drawn. Sounds and quality profile excluded (browser-only). Final pass: gloss is stored only, as on the web (no CSS reads --gloss, checked). Animation speed is not applied: the web sets CSS transition durations, and Dart Material widgets have fixed durations; animations off removes page transitions and ripples. The picker starts on 'Device time' (empty zone), which shows the same time as the device zone would; the device zone name is not read (flutter_timezone 2.x breaks the Android build on a Kotlin/Java JVM target mismatch, so it was removed). Drawer is grouped by section in the web's order with headers and is gated; it keeps every Dart page in the list (the web shows only section entry pages, but the Dart dashboards have no sub-links yet). Load rule added to normalizeDb (web data load): section 3 removed, section 4 brings section 10. The settings toggle itself does not add 10, as on the web. |
| study-chemistry-lab | PARTIAL |
| study-dashboard | PARTIAL |
| study-grades | PARTIAL |
| study-physics-space | PARTIAL |
| study-tasks | PARTIAL |
| study-timer | PARTIAL |
| tasks | DONE | One shared list page (lib/sections/life_list_page.dart) ported from the web's renderList(), the last definition of routes.tasks/habits/notes/goals. Checked against the web code: search, period filter (all, today, week, month), add and edit dialog with basic fields and the collapsible advanced customisation (web addForm: general group and type-specific group, with selects, dates and times; empty values removed, legacy values prefilled), edit on open items, delete with confirm, check to complete through the completeLife dialog (manual / auto-achievement / normal), habit streak line ('Streak: N'), goal +10% (open goals only; 100% runs completeLife), achievement button on completed items without a recorded achievement, notes have no checkbox. Web difference kept on purpose: tasks are stored with sourceType 'tasks' and the list does not record the task badge (the web's final list page does not call recordTaskAchievement). Goals: 'successCriteria' appears twice in the web form under one key; Dart shares one field. Not run on a device yet. |

## JavaScript functions (239)
| line | function | status |
|---|---|---|
| 241 | isEditable | TODO |
| 818 | localize | TODO |
| 818 | closeSplash | TODO |
| 985 | getDeviceLanguage | TODO |
| 1011 | t | TODO |
| 1012 | tp | TODO |
| 1038 | sectionTranslationScope | TODO |
| 1041 | sectionOf | TODO |
| 1042 | titleOf | TODO |
| 1051 | accentName | TODO |
| 1054 | hexToHsl | TODO |
| 1055 | hslToHex | TODO |
| 1056 | withL | TODO |
| 1057 | withLS | TODO |
| 1058 | hexToRgb | TODO |
| 1059 | rgba | TODO |
| 1079 | resetDBForStorageScope | TODO |
| 1083 | activateStorageScope | TODO |
| 1095 | load | TODO |
| 1143 | fireConfetti | TODO |
| 1166 | getSectionPoints | TODO |
| 1181 | getLevel | TODO |
| 1182 | updateLevels | TODO |
| 1202 | save | TODO |
| 1216 | toast | TODO |
| 1217 | toEn | TODO |
| 1218 | todayKey | TODO |
| 1219 | getLocale | TODO |
| 1220 | arDate | TODO |
| 1221 | arShort | TODO |
| 1222 | arFullTime | TODO |
| 1223 | esc | TODO |
| 1224 | dayName | TODO |
| 1226 | fmtSize | TODO |
| 1229 | getTips | TODO |
| 1230 | getRandomTips | TODO |
| 1231 | tipsCardHTML | TODO |
| 1233 | searchBarHTML | TODO |
| 1234 | bindSearch | TODO |
| 1235 | filterList | TODO |
| 1236 | confirmBox | TODO |
| 1241 | getDays | TODO |
| 1244 | getCategories | TODO |
| 1302 | getExDb | TODO |
| 1303 | getExercisesByCat | TODO |
| 1304 | getExerciseByName | TODO |
| 1305 | diffLabel | TODO |
| 1306 | diffClass | TODO |
| 1309 | getStudyTips | TODO |
| 1311 | getDisplayNow | TODO |
| 1328 | updateDateTime | TODO |
| 1332 | applyPalette | TODO |
| 1333 | applyPreferences | TODO |
| 1334 | applyTheme | TODO |
| 1335 | applyLanguage | TODO |
| 1339 | navigate | TODO |
| 1410 | appSvgIcon | TODO |
| 1415 | bottomNavIcon | TODO |
| 1439 | renderBottomNav | TODO |
| 1474 | buildDrawer | TODO |
| 1504 | renderDrawerActive | TODO |
| 1505 | openDrawer | TODO |
| 1506 | closeDrawer | TODO |
| 1511 | rebuildUIAfterLangChange | TODO |
| 1533 | createAdBanner | TODO |
| 1713 | copyToClipboard | TODO |
| 1714 | fallbackCopy | TODO |
| 1715 | shareApp | TODO |
| 1780 | achievementState | PARTIAL |
| 1790 | recordTaskAchievement | PARTIAL |
| 1791 | recordGoalAchievement | PARTIAL |
| 1795 | achievementCopy | TODO |
| 1796 | checkAchievementUnlocks | PARTIAL |
| 1797 | achievementsHTML | TODO |
| 1802 | formatTaskDuration | TODO |
| 1823 | getPriorityMeta | TODO |
| 1824 | draw | TODO |
| 1832 | add | TODO |
| 1854 | draw | TODO |
| 1855 | add | TODO |
| 1868 | draw | TODO |
| 1880 | draw | TODO |
| 2296 | validateBackupData | TODO |
| 2334 | readBackupDocument | TODO |
| 2347 | buildBackupPreview | TODO |
| 2363 | buildRestoredDatabase | TODO |
| 2515 | dC | TODO |
| 2539 | draw | TODO |
| 2552 | draw | TODO |
| 2568 | draw | TODO |
| 2575 | showExDetail | TODO |
| 2598 | renderMyPlans | TODO |
| 2605 | openPlanEditor | TODO |
| 2620 | renderDaysGrid | TODO |
| 2622 | renderDayEditor | TODO |
| 2634 | getTodayDayKey | TODO |
| 2636 | renderTodayPlan | TODO |
| 2642 | renderProgress | TODO |
| 2743 | renderCalcInfo | DONE |
| 2750 | renderCalcContent | DONE |
| 2755 | playCalcClick | EXCLUDED (browser sounds) |
| 2777 | bindCalcLongDelete | DONE |
| 2801 | toggleBasicOperandSign | DONE |
| 2826 | renderBasicCalc | DONE |
| 2846 | evaluateMathExpression | DONE |
| 2854 | factorial | DONE |
| 2855 | prefix | DONE |
| 2856 | parse | DONE |
| 2863 | safeEval | DONE |
| 2865 | renderSciCalc | DONE |
| 2885 | updateHint | DONE |
| 2896 | factorial | DONE |
| 2897 | evalSciExpr | DONE |
| 2913 | renderConverter | DONE |
| 2923 | setupUnitConverter | DONE |
| 2925 | doConvert | DONE |
| 2932 | convertValue | DONE |
| 2937 | setupElectricCalc | DONE |
| 2963 | ensureStudyData | TODO |
| 2972 | formatStudyTime | TODO |
| 2973 | studyTodayKey | TODO |
| 2974 | studyDurationLabel | TODO |
| 2975 | studySaveSession | TODO |
| 2976 | pauseStudyTimer | TODO |
| 2977 | studyTimerTick | TODO |
| 3015 | unlockStudyAudio | TODO |
| 3024 | playStudyTimerAlarm | TODO |
| 3038 | playStudyTimerRunSound | TODO |
| 3051 | showTip | TODO |
| 3106 | draw | TODO |
| 3132 | closeAll | TODO |
| 3166 | drawInputs | TODO |
| 3167 | drawRecords | TODO |
| 3172 | getGrade | TODO |
| 3189 | saveEd | TODO |
| 3190 | runPreview | TODO |
| 3191 | exportProject | TODO |
| 3204 | importProject | TODO |
| 3208 | draw | TODO |
| 3217 | openPdfDB | TODO |
| 3218 | savePdfFile | TODO |
| 3219 | getPdfFile | TODO |
| 3220 | deletePdfFile | TODO |
| 3231 | openPdf | TODO |
| 3241 | renderPdfPage | TODO |
| 3246 | draw | TODO |
| 3254 | startOnboarding | TODO |
| 3276 | refreshLoginTexts | TODO |
| 3287 | refreshOnbTexts | TODO |
| 3303 | setupAuth | TODO |
| 3316 | updateAuthTexts | TODO |
| 3589 | getGuestProfileCandidates | TODO |
| 3627 | renderGuestProfilePicker | TODO |
| 3649 | activateGuestProfile | TODO |
| 3666 | init | TODO |
| 3766 | afterLogin | TODO |
| 3786 | mlRefreshLiveUsage | TODO |
| 3798 | mlSyncUsageToCloud | TODO |
| 3838 | autoSelect | TODO |
| 3936 | mlIsCloudUser | TODO |
| 3937 | mlWalletRef | TODO |
| 3938 | mlRefreshWallet | TODO |
| 3957 | getXp | TODO |
| 3958 | threshold | TODO |
| 3959 | getLevel | TODO |
| 3960 | addXP | TODO |
| 4012 | earnedReports | TODO |
| 4013 | currentReport | TODO |
| 4014 | levelName | TODO |
| 4015 | addProgressChip | TODO |
| 4020 | buildModal | TODO |
| 4021 | openProgress | TODO |
| 4022 | renderProgress | TODO |
| 4039 | clearRewardTimers | TODO |
| 4040 | closeRewardModal | TODO |
| 4046 | buildSponsor | TODO |
| 4061 | startReward | TODO |
| 4073 | paint | TODO |
| 4101 | applyColor | TODO |
| 4102 | applyReportTemplate | TODO |
| 4103 | attachReportSelector | TODO |
| 4104 | decorateSounds | TODO |
| 4108 | playSynth | TODO |
| 4114 | syncTimeXP | TODO |
| 4115 | syncBadgeXP | TODO |
| 4116 | init | TODO |
| 4136 | countryLabel | TODO |
| 4137 | ensureUI | TODO |
| 4177 | persist | TODO |
| 4200 | renderClock | TODO |
| 4235 | countryNames | TODO |
| 4241 | prefs | TODO |
| 4242 | localizedCountry | TODO |
| 4259 | setupCountry | TODO |
| 4284 | status | TODO |
| 4285 | load | TODO |
| 4286 | render | TODO |
| 4294 | form | TODO |
| 4303 | saveContact | TODO |
| 4309 | removeContact | TODO |
| 4310 | importRows | TODO |
| 4324 | parseVcf | TODO |
| 4330 | exportVcf | TODO |
| 4337 | openEditor | TODO |
| 4349 | importDevice | TODO |
| 4357 | installRoute | TODO |
| 4563 | makeIcon | TODO |
| 4564 | processTextNode | TODO |
| 4567 | scan | TODO |
| 4568 | start | TODO |
| 4585 | ensureLife | TODO |
| 4586 | lifeModal | TODO |
| 4587 | normalPoints | PARTIAL |
| 4588 | addLifeAchievement | PARTIAL |
| 4589 | completeLife | TODO |
| 4590 | toolbar | TODO |
| 4591 | periodFilter | TODO |
| 4592 | renderList | TODO |
| 4593 | items | TODO |
| 4594 | draw | TODO |
| 4595 | addForm | TODO |
| 4660 | installLifeSettings | TODO |
| 4744 | dayStart | TODO |
| 4745 | dayKey | TODO |
| 4746 | waterUnit | PARTIAL |
| 4747 | rec | TODO |
| 4748 | reward | PARTIAL |
| 4749 | saveHealth | TODO |
| 4750 | dialog | TODO |
| 4751 | waterRewardExtra | PARTIAL |
| 4752 | askWaterCompletion | PARTIAL |
| 4753 | reverseWaterRewardClaims | PARTIAL |
| 4816 | renderWater | PARTIAL |
| 4906 | draw | TODO |
| 4908 | planTemplates | TODO |
| 4909 | draw | TODO |
| 4911 | getWeekStartIndex | TODO |
| 4912 | weekStartDate | TODO |
| 4913 | checkPlanWeek | TODO |

