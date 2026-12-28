(function () {
  'use strict';

  const STORAGE_KEY = 'local_app_builder_v1';

  const DEFAULT_STATE = () => ({
    files: [],
    activeFileId: null,
    system: {
      appName: '',
      packageId: '',
      appVersion: '',
      versionCode: '',
      minSdk: '',
      wallpaperDataUrl: '',
      wallpaperColor: '#ffffff',
      iconDataUrl: '',
      iconShape: 'rounded',
      iconBg: '#1f4b99',
      inCallTitle: '',
      inCallBg: '#1e293b',
      outCallTitle: '',
      outCallBg: '#0f172a',
      ringtoneName: '',
      ringtoneDataUrl: ''
    },
    cert: {
      alias: '',
      owner: '',
      country: '',
      pem: '',
      fingerprint: '',
      createdAt: ''
    }
  });

  let state = loadState();
  let audioCtx = null;
  let oscillator = null;

  function loadState() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (!raw) return DEFAULT_STATE();
      const parsed = JSON.parse(raw);
      return {
        files: Array.isArray(parsed.files) ? parsed.files : [],
        activeFileId: parsed.activeFileId || null,
        system: Object.assign(DEFAULT_STATE().system, parsed.system || {}),
        cert: Object.assign(DEFAULT_STATE().cert, parsed.cert || {})
      };
    } catch (e) {
      return DEFAULT_STATE();
    }
  }

  function saveState(notify) {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
      if (notify) toast('تم الحفظ محلياً في المتصفح.');
    } catch (e) {
      toast('تعذر الحفظ المحلي. قد تكون مساحة التخزين ممتلئة.');
    }
  }

  function toast(msg) {
    const el = document.getElementById('toast');
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(toast._t);
    toast._t = setTimeout(() => el.classList.remove('show'), 2600);
  }

  function downloadText(filename, text, mime) {
    const blob = new Blob([text], { type: mime || 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  // Navigation
  document.querySelectorAll('.nav-tab').forEach(btn => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('.nav-tab').forEach(b => b.classList.remove('active'));
      document.querySelectorAll('.view-panel').forEach(p => p.classList.remove('active'));
      btn.classList.add('active');
      const target = document.getElementById('view-' + btn.dataset.view);
      if (target) target.classList.add('active');
    });
  });

  // Clock
  function updateClock() {
    const d = new Date();
    const hh = String(d.getHours()).padStart(2, '0');
    const mm = String(d.getMinutes()).padStart(2, '0');
    document.getElementById('statusTime').textContent = hh + ':' + mm;
  }
  updateClock();
  setInterval(updateClock, 30000);

  // Files & Editor
  const fileListEl = document.getElementById('fileList');
  const codeEditor = document.getElementById('codeEditor');
  const langSelect = document.getElementById('langSelect');
  const activeFileNameEl = document.getElementById('activeFileName');
  const previewFrame = document.getElementById('previewFrame');
  const phoneScreen = document.getElementById('phoneScreen');

  function getActiveFile() {
    return state.files.find(f => f.id === state.activeFileId) || null;
  }

  function renderFiles() {
    fileListEl.innerHTML = '';
    if (!state.files.length) {
      const empty = document.createElement('div');
      empty.className = 'empty-state';
      empty.textContent = 'لا توجد ملفات بعد. اضغط على زر "ملف" لإضافة أول ملف.';
      fileListEl.appendChild(empty);
      activeFileNameEl.textContent = 'لا يوجد ملف محدد';
      codeEditor.value = '';
      codeEditor.disabled = true;
      return;
    }

    codeEditor.disabled = false;
    state.files.forEach(file => {
      const row = document.createElement('div');
      row.className = 'file-item' + (file.id === state.activeFileId ? ' active' : '');

      const name = document.createElement('span');
      name.className = 'file-name';
      name.textContent = file.name;

      const del = document.createElement('button');
      del.className = 'file-del';
      del.type = 'button';
      del.title = 'حذف الملف';
      del.innerHTML = '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>';
      del.addEventListener('click', e => {
        e.stopPropagation();
        state.files = state.files.filter(f => f.id !== file.id);
        if (state.activeFileId === file.id) {
          state.activeFileId = state.files.length ? state.files[0].id : null;
        }
        saveState(false);
        renderFiles();
        syncActiveFile();
      });

      row.addEventListener('click', () => {
        state.activeFileId = file.id;
        saveState(false);
        renderFiles();
        syncActiveFile();
      });

      row.appendChild(name);
      row.appendChild(del);
      fileListEl.appendChild(row);
    });
  }

  function syncActiveFile() {
    const file = getActiveFile();
    if (!file) {
      activeFileNameEl.textContent = 'لا يوجد ملف محدد';
      codeEditor.value = '';
      codeEditor.disabled = true;
      return;
    }
    codeEditor.disabled = false;
    activeFileNameEl.textContent = file.name;
    langSelect.value = file.lang || 'html';
    codeEditor.value = file.content || '';
  }

  document.getElementById('btnAddFile').addEventListener('click', () => {
    const name = prompt('أدخل اسم الملف (مثال: index.html أو MainActivity.kt أو main.dart):');
    if (!name || !name.trim()) return;
    const trimmed = name.trim();
    const ext = trimmed.includes('.') ? trimmed.split('.').pop().toLowerCase() : '';
    const langMap = {
      html: 'html', htm: 'html', css: 'css', js: 'javascript',
      kt: 'kotlin', java: 'java', dart: 'dart', swift: 'swift',
      xml: 'xml', py: 'python', json: 'json'
    };
    const file = {
      id: 'f_' + Date.now() + '_' + Math.random().toString(36).slice(2, 6),
      name: trimmed,
      lang: langMap[ext] || langSelect.value || 'html',
      content: ''
    };
    state.files.push(file);
    state.activeFileId = file.id;
    saveState(false);
    renderFiles();
    syncActiveFile();
    codeEditor.focus();
  });

  codeEditor.addEventListener('input', () => {
    const file = getActiveFile();
    if (!file) return;
    file.content = codeEditor.value;
    saveState(false);
  });

  langSelect.addEventListener('change', () => {
    const file = getActiveFile();
    if (!file) return;
    file.lang = langSelect.value;
    saveState(false);
  });

  function runPreview() {
    const htmlFile = state.files.find(f => f.lang === 'html');
    const cssFiles = state.files.filter(f => f.lang === 'css').map(f => f.content).join('\n');
    const jsFiles = state.files.filter(f => f.lang === 'javascript').map(f => f.content).join('\n');

    const bgStyle = state.system.wallpaperDataUrl
      ? `background:url(${state.system.wallpaperDataUrl}) center/cover no-repeat;`
      : `background:${state.system.wallpaperColor || '#ffffff'};`;

    let doc = '';
    if (htmlFile && htmlFile.content.trim()) {
      doc = htmlFile.content;
      if (cssFiles) doc += `<style>${cssFiles}</style>`;
      if (jsFiles) doc += `<script>${jsFiles}<\/script>`;
    } else {
      doc = `<!DOCTYPE html><html lang="ar" dir="rtl"><head><meta charset="UTF-8"><style>body{margin:0;height:100vh;display:flex;align-items:center;justify-content:center;font-family:system-ui,sans-serif;color:#475569;${bgStyle}}</style></head><body><div>لا توجد واجهة HTML للمعاينة بعد.</div></body></html>`;
    }
    phoneScreen.style.backgroundColor = state.system.wallpaperColor || '#ffffff';
    phoneScreen.style.backgroundImage = state.system.wallpaperDataUrl ? `url(${state.system.wallpaperDataUrl})` : 'none';
    previewFrame.srcdoc = doc;
  }

  document.getElementById('btnRunPreview').addEventListener('click', () => {
    runPreview();
    toast('تم تحديث المعاينة.');
  });

  // System settings binding
  function bindText(id, key, onUpdate) {
    const el = document.getElementById(id);
    el.value = state.system[key] || '';
    el.addEventListener('input', () => {
      state.system[key] = el.value;
      saveState(false);
      if (onUpdate) onUpdate();
    });
  }

  function applySystemPreviews() {
    document.getElementById('previewAppLabel').textContent = state.system.appName || '';
    const iconEl = document.getElementById('iconPreview');
    iconEl.className = 'app-icon-sample ' + (state.system.iconShape || 'rounded');
    iconEl.style.background = state.system.iconBg || '#1f4b99';
    if (state.system.iconDataUrl) {
      iconEl.innerHTML = `<img src="${state.system.iconDataUrl}" alt="أيقونة التطبيق">`;
    } else {
      iconEl.textContent = state.system.appName ? state.system.appName.slice(0, 2) : '';
    }
    document.getElementById('iconPreviewLabel').textContent = state.system.appName || 'معاينة الأيقونة';

    const inCallPreview = document.getElementById('inCallPreview');
    inCallPreview.style.background = state.system.inCallBg || '#1e293b';
    document.getElementById('inCallPreviewTitle').textContent = state.system.inCallTitle || 'مكالمة واردة';

    const outCallPreview = document.getElementById('outCallPreview');
    outCallPreview.style.background = state.system.outCallBg || '#0f172a';
    document.getElementById('outCallPreviewTitle').textContent = state.system.outCallTitle || 'جاري الاتصال...';

    document.getElementById('ringtoneStatus').textContent = state.system.ringtoneName
      ? 'النغمة المحددة: ' + state.system.ringtoneName
      : 'لم يتم تحديد نغمة مخصصة.';

    runPreview();
  }

  bindText('appName', 'appName', applySystemPreviews);
  bindText('packageId', 'packageId');
  bindText('appVersion', 'appVersion');
  bindText('versionCode', 'versionCode');
  bindText('minSdk', 'minSdk');
  bindText('wallpaperColor', 'wallpaperColor', applySystemPreviews);
  bindText('iconShape', 'iconShape', applySystemPreviews);
  bindText('iconBg', 'iconBg', applySystemPreviews);
  bindText('inCallTitle', 'inCallTitle', applySystemPreviews);
  bindText('inCallBg', 'inCallBg', applySystemPreviews);
  bindText('outCallTitle', 'outCallTitle', applySystemPreviews);
  bindText('outCallBg', 'outCallBg', applySystemPreviews);

  document.getElementById('wallpaperFile').addEventListener('change', e => {
    const file = e.target.files[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      state.system.wallpaperDataUrl = reader.result;
      saveState(false);
      applySystemPreviews();
      toast('تم تعيين خلفية التطبيق.');
    };
    reader.readAsDataURL(file);
  });

  document.getElementById('btnClearWallpaper').addEventListener('click', () => {
    state.system.wallpaperDataUrl = '';
    document.getElementById('wallpaperFile').value = '';
    saveState(false);
    applySystemPreviews();
  });

  document.getElementById('iconFile').addEventListener('change', e => {
    const file = e.target.files[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      state.system.iconDataUrl = reader.result;
      saveState(false);
      applySystemPreviews();
      toast('تم تعيين أيقونة التطبيق.');
    };
    reader.readAsDataURL(file);
  });

  document.getElementById('ringtoneFile').addEventListener('change', e => {
    const file = e.target.files[0];
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      state.system.ringtoneName = file.name;
      state.system.ringtoneDataUrl = reader.result;
      saveState(false);
      applySystemPreviews();
      toast('تم تعيين نغمة الرنين.');
    };
    reader.readAsDataURL(file);
  });

  function stopRingtone() {
    const audio = document.getElementById('ringtoneAudio');
    audio.pause();
    audio.currentTime = 0;
    if (oscillator) {
      try { oscillator.stop(); } catch (e) {}
      oscillator = null;
    }
  }

  document.getElementById('btnPlayRingtone').addEventListener('click', () => {
    stopRingtone();
    if (state.system.ringtoneDataUrl) {
      const audio = document.getElementById('ringtoneAudio');
      audio.src = state.system.ringtoneDataUrl;
      audio.play().catch(() => toast('تعذر تشغيل الملف الصوتي.'));
      return;
    }
    try {
      audioCtx = audioCtx || new (window.AudioContext || window.webkitAudioContext)();
      oscillator = audioCtx.createOscillator();
      const gain = audioCtx.createGain();
      oscillator.type = 'sine';
      oscillator.frequency.setValueAtTime(523.25, audioCtx.currentTime);
      gain.gain.setValueAtTime(0.08, audioCtx.currentTime);
      oscillator.connect(gain);
      gain.connect(audioCtx.destination);
      oscillator.start();
      setTimeout(stopRingtone, 1200);
    } catch (e) {
      toast('المتصفح لا يدعم تشغيل النغمة الافتراضية.');
    }
  });

  document.getElementById('btnStopRingtone').addEventListener('click', stopRingtone);

  // Signing certificate
  const certAlias = document.getElementById('certAlias');
  const certOwner = document.getElementById('certOwner');
  const certCountry = document.getElementById('certCountry');
  const certOutput = document.getElementById('certOutput');

  function syncCertUI() {
    certAlias.value = state.cert.alias || '';
    certOwner.value = state.cert.owner || '';
    certCountry.value = state.cert.country || '';
    if (state.cert.pem) {
      certOutput.textContent = state.cert.pem + '\nSHA-256: ' + state.cert.fingerprint;
    } else {
      certOutput.textContent = 'لم يتم توليد شهادة بعد.';
    }
  }

  async function sha256Hex(str) {
    const data = new TextEncoder().encode(str);
    const hash = await crypto.subtle.digest('SHA-256', data);
    return Array.from(new Uint8Array(hash))
      .map(b => b.toString(16).padStart(2, '0').toUpperCase())
      .join(':');
  }

  document.getElementById('btnGenerateCert').addEventListener('click', async () => {
    const alias = certAlias.value.trim();
    const owner = certOwner.value.trim();
    const country = (certCountry.value.trim() || 'XX').toUpperCase();
    if (!alias || !owner) {
      toast('يرجى إدخال الاسم المستعار واسم المطور.');
      return;
    }
    const createdAt = new Date().toISOString();
    const payload = JSON.stringify({ alias, owner, country, createdAt, nonce: Math.random().toString(36).slice(2) });
    const fp = await sha256Hex(payload);
    const b64 = btoa(unescape(encodeURIComponent(payload)));
    const pem = [
      '-----BEGIN DEVELOPER CERTIFICATE-----',
      b64.match(/.{1,64}/g).join('\n'),
      '-----END DEVELOPER CERTIFICATE-----'
    ].join('\n');

    state.cert = { alias, owner, country, pem, fingerprint: fp, createdAt };
    saveState(false);
    syncCertUI();
    toast('تم توليد شهادة التوقيع محلياً.');
  });

  document.getElementById('btnExportCert').addEventListener('click', () => {
    if (!state.cert.pem) {
      toast('قم بتوليد الشهادة أولاً.');
      return;
    }
    downloadText((state.cert.alias || 'developer') + '.pem', state.cert.pem + '\n', 'application/x-pem-file');
  });

  function buildManifestXml() {
    const pkg = state.system.packageId || 'com.example.app';
    const label = state.system.appName || 'App';
    const verName = state.system.appVersion || '1.0.0';
    const verCode = state.system.versionCode || '1';
    return `<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="${pkg}"
    android:versionCode="${verCode}"
    android:versionName="${verName}">
    <application
        android:label="${label}"
        android:icon="@mipmap/ic_launcher">
        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
`;
  }

  function buildGradleText() {
    const pkg = state.system.packageId || 'com.example.app';
    const verName = state.system.appVersion || '1.0.0';
    const verCode = state.system.versionCode || '1';
    const minSdk = state.system.minSdk || '24';
    return `android {
    namespace "${pkg}"
    compileSdk 34

    defaultConfig {
        applicationId "${pkg}"
        minSdk ${minSdk}
        targetSdk 34
        versionCode ${verCode}
        versionName "${verName}"
    }

    signingConfigs {
        release {
            keyAlias "${state.cert.alias || 'my-release-key'}"
            // ضع مسار keystore الخاص بك عند البناء عبر Android Studio / Gradle
        }
    }
}
`;
  }

  document.getElementById('btnExportManifest').addEventListener('click', () => {
    downloadText('AndroidManifest.xml', buildManifestXml(), 'application/xml');
  });

  document.getElementById('btnExportGradle').addEventListener('click', () => {
    downloadText('build.gradle', buildGradleText(), 'text/plain');
  });

  document.getElementById('btnExportLocalApk').addEventListener('click', () => {
    const fileBase = (state.system.packageId || state.system.appName || 'my-app').replace(/[^a-zA-Z0-9._-]/g, '_');
    const entries = [
      { name: 'AndroidManifest.xml', data: buildManifestXml() },
      { name: 'build.gradle', data: buildGradleText() },
      { name: 'app-config.json', data: JSON.stringify(state.system, null, 2) },
      { name: 'META-INF/CERT.PEM', data: state.cert.pem || '' }
    ];
    state.files.forEach(f => {
      entries.push({ name: 'assets/' + f.name, data: f.content || '' });
    });

    const encoder = new TextEncoder();
    const localParts = [];
    const centralParts = [];
    let offset = 0;

    function u16(v) { return [v & 0xff, (v >> 8) & 0xff]; }
    function u32(v) { return [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff]; }

    entries.forEach(entry => {
      const nameBytes = encoder.encode(entry.name);
      const dataBytes = encoder.encode(entry.data);
      const localHeader = new Uint8Array([
        0x50, 0x4b, 0x03, 0x04,
        ...u16(20), ...u16(0), ...u16(0), ...u16(0), ...u16(0),
        ...u32(0), ...u32(dataBytes.length), ...u32(dataBytes.length),
        ...u16(nameBytes.length), ...u16(0),
        ...nameBytes
      ]);
      localParts.push(localHeader, dataBytes);

      const centralHeader = new Uint8Array([
        0x50, 0x4b, 0x01, 0x02,
        ...u16(20), ...u16(20), ...u16(0), ...u16(0), ...u16(0), ...u16(0),
        ...u32(0), ...u32(dataBytes.length), ...u32(dataBytes.length),
        ...u16(nameBytes.length), ...u16(0), ...u16(0),
        ...u16(0), ...u16(0), ...u32(0), ...u32(offset),
        ...nameBytes
      ]);
      centralParts.push(centralHeader);
      offset += localHeader.length + dataBytes.length;
    });

    const centralSize = centralParts.reduce((s, p) => s + p.length, 0);
    const eocd = new Uint8Array([
      0x50, 0x4b, 0x05, 0x06,
      ...u16(0), ...u16(0),
      ...u16(entries.length), ...u16(entries.length),
      ...u32(centralSize), ...u32(offset),
      ...u16(0)
    ]);

    const blob = new Blob([...localParts, ...centralParts, eocd], { type: 'application/vnd.android.package-archive' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = fileBase + '.apk';
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
    toast('تم تصدير ملف ' + fileBase + '.apk محلياً.');
  });

  document.getElementById('btnExportApkBundle').addEventListener('click', () => {
    const bundle = {
      exportedAt: new Date().toISOString(),
      app: state.system,
      certificate: state.cert,
      androidManifestXml: buildManifestXml(),
      buildGradle: buildGradleText(),
      files: state.files
    };
    const fileBase = (state.system.packageId || state.system.appName || 'app-project').replace(/[^a-zA-Z0-9._-]/g, '_');
    downloadText(fileBase + '-apk-bundle.json', JSON.stringify(bundle, null, 2), 'application/json');
    toast('تم تصدير حزمة المشروع.');
  });

  // Save & Reset
  document.getElementById('btnSaveLocal').addEventListener('click', () => saveState(true));

  document.getElementById('btnResetAll').addEventListener('click', () => {
    if (!confirm('هل تريد حذف جميع الملفات والإعدادات والبيانات المحلية؟')) return;
    localStorage.removeItem(STORAGE_KEY);
    state = DEFAULT_STATE();
    renderFiles();
    syncActiveFile();
    document.getElementById('wallpaperFile').value = '';
    document.getElementById('iconFile').value = '';
    document.getElementById('ringtoneFile').value = '';
    ['appName', 'packageId', 'appVersion', 'versionCode', 'minSdk', 'inCallTitle', 'outCallTitle'].forEach(id => {
      document.getElementById(id).value = '';
    });
    document.getElementById('wallpaperColor').value = '#ffffff';
    document.getElementById('iconShape').value = 'rounded';
    document.getElementById('iconBg').value = '#1f4b99';
    document.getElementById('inCallBg').value = '#1e293b';
    document.getElementById('outCallBg').value = '#0f172a';
    applySystemPreviews();
    syncCertUI();
    toast('تم تفريغ جميع البيانات المحلية.');
  });

  // Flutter APK Build Bridge inside the website
  const ghTokenEl = document.getElementById('ghToken');
  const ghBranchEl = document.getElementById('ghBranch');
  const flutterStatusEl = document.getElementById('flutterBuildStatus');
  if (ghTokenEl) {
    ghTokenEl.value = localStorage.getItem('local_gh_token') || '';
    ghTokenEl.addEventListener('input', () => {
      localStorage.setItem('local_gh_token', ghTokenEl.value.trim());
    });
  }

  const buildModal = document.getElementById('buildModal');
  const buildModalStatus = document.getElementById('buildModalStatus');
  const buildModalDownload = document.getElementById('buildModalDownload');
  const buildModalClose = document.getElementById('buildModalClose');
  let pollTimer = null;

  function stopPolling() {
    if (pollTimer) {
      clearInterval(pollTimer);
      pollTimer = null;
    }
  }

  function openBuildModal(text, showDownload) {
    if (!buildModal) return;
    buildModalStatus.textContent = text;
    buildModalDownload.style.display = showDownload ? 'inline-flex' : 'none';
    buildModal.classList.add('show');
  }

  if (buildModalClose) {
    buildModalClose.addEventListener('click', () => {
      stopPolling();
      buildModal.classList.remove('show');
    });
  }

  async function checkFlutterBuildStatus(updateModal) {
    const token = (ghTokenEl.value || '').trim();
    const branch = (ghBranchEl.value || 'main').trim();
    const headers = token ? { Authorization: 'Bearer ' + token } : {};
    if (!updateModal) flutterStatusEl.textContent = 'جاري جلب حالة آخر بناء...';
    try {
      const res = await fetch(
        `https://api.github.com/repos/xamiy1/lQmylife/actions/workflows/build-flutter-apk.yml/runs?branch=${encodeURIComponent(branch)}&per_page=1`,
        { headers }
      );
      if (!res.ok) throw new Error('HTTP ' + res.status);
      const data = await res.json();
      const run = data.workflow_runs && data.workflow_runs[0];
      if (!run) {
        flutterStatusEl.textContent = 'لا توجد عمليات بناء بعد على هذا الفرع.';
        if (updateModal) openBuildModal('لا توجد عمليات بناء بعد على هذا الفرع.', false);
        return;
      }
      const statusText =
        `الحالة: ${run.status}` +
        (run.conclusion ? ` (${run.conclusion})` : '') +
        `\nالرابط: ${run.html_url}`;
      flutterStatusEl.textContent = statusText;

      if (updateModal) {
        if (run.status === 'completed' && run.conclusion === 'success') {
          stopPolling();
          openBuildModal('اكتمل بناء ملف APK بنجاح. يمكنك الآن التحميل والتثبيت مباشرة.', true);
        } else if (run.status === 'completed') {
          stopPolling();
          openBuildModal('انتهى البناء بحالة: ' + (run.conclusion || 'غير مكتمل'), false);
        } else {
          openBuildModal('جاري بناء التطبيق على الخادم... الحالة الحالية: ' + run.status, false);
        }
      }
    } catch (e) {
      flutterStatusEl.textContent = 'تعذر جلب الحالة: ' + e.message;
      if (updateModal) openBuildModal('تعذر جلب الحالة: ' + e.message, false);
    }
  }

  const btnTrigger = document.getElementById('btnTriggerFlutterBuild');
  if (btnTrigger) {
    btnTrigger.addEventListener('click', async () => {
      const token = (ghTokenEl.value || '').trim();
      const branch = (ghBranchEl.value || 'main').trim();
      if (!token) {
        toast('أدخل GitHub Token أولاً.');
        return;
      }
      const pkg = (state.system.packageId || 'com.example.daily_life_app').trim();
      const parts = pkg.split('.');
      const projectName = parts.length > 1 ? parts.pop() : 'daily_life_app';
      const org = parts.length ? parts.join('.') : 'com.example';
      const version = (state.system.appVersion || '1.0.0') + '+' + (state.system.versionCode || '1');

      stopPolling();
      openBuildModal('جاري إرسال طلب بناء Flutter APK...', false);
      flutterStatusEl.textContent = 'جاري إرسال طلب بناء Flutter APK...';
      try {
        const res = await fetch(
          'https://api.github.com/repos/xamiy1/lQmylife/actions/workflows/build-flutter-apk.yml/dispatches',
          {
            method: 'POST',
            headers: {
              Authorization: 'Bearer ' + token,
              Accept: 'application/vnd.github+json',
              'Content-Type': 'application/json'
            },
            body: JSON.stringify({
              ref: branch,
              inputs: {
                app_name: state.system.appName || 'تنظيم الحياة اليومية',
                org,
                project_name: projectName.replace(/[^a-zA-Z0-9_]/g, '_') || 'daily_life_app',
                version
              }
            })
          }
        );
        if (res.status === 204) {
          openBuildModal('تم بدء البناء بنجاح. يتم تحديث الحالة تلقائياً كل 10 ثوانٍ حتى يجهز زر التحميل.', false);
          flutterStatusEl.textContent = 'تم بدء البناء بنجاح. يتم التحديث تلقائياً...';
          pollTimer = setInterval(() => checkFlutterBuildStatus(true), 10000);
          setTimeout(() => checkFlutterBuildStatus(true), 6000);
        } else {
          openBuildModal('فشل بدء البناء: HTTP ' + res.status, false);
          flutterStatusEl.textContent = 'فشل بدء البناء: HTTP ' + res.status;
        }
      } catch (e) {
        openBuildModal('خطأ في الاتصال: ' + e.message, false);
        flutterStatusEl.textContent = 'خطأ في الاتصال: ' + e.message;
      }
    });
  }

  const btnCheck = document.getElementById('btnCheckFlutterBuild');
  if (btnCheck) btnCheck.addEventListener('click', () => checkFlutterBuildStatus(true));

  // Init
  renderFiles();
  syncActiveFile();
  applySystemPreviews();
  syncCertUI();
})();
