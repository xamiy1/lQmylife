'use strict';

const http = require('http');
const fs = require('fs');
const path = require('path');
const { execFile } = require('child_process');

const PORT = Number(process.env.PORT || 3000);
const ROOT = path.resolve(__dirname, '..');
const TEMPLATE_DIR = path.join(ROOT, 'android-template');
const ASSETS_DIR = path.join(TEMPLATE_DIR, 'app', 'src', 'main', 'assets');
const KEYSTORE_PATH = path.join(TEMPLATE_DIR, 'app', 'release.keystore');

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg'
};

function sendJson(res, status, obj) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(obj));
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    req.on('data', c => chunks.push(c));
    req.on('end', () => resolve(Buffer.concat(chunks).toString('utf8')));
    req.on('error', reject);
  });
}

function safeName(val, fallback) {
  const s = String(val || '').trim();
  return s ? s.replace(/[^a-zA-Z0-9._-]/g, '_') : fallback;
}

function ensureKeystore(appName) {
  return new Promise((resolve, reject) => {
    if (fs.existsSync(KEYSTORE_PATH)) return resolve();
    execFile('keytool', [
      '-genkeypair', '-v',
      '-keystore', KEYSTORE_PATH,
      '-alias', 'my-release-key',
      '-keyalg', 'RSA', '-keysize', '2048', '-validity', '10000',
      '-storepass', 'android', '-keypass', 'android',
      '-dname', `CN=${safeName(appName, 'xamyday')}, O=LocalDev, C=SA`
    ], (err, stdout, stderr) => {
      if (err) return reject(new Error(stderr || err.message));
      resolve();
    });
  });
}

function writeAssets(files) {
  fs.mkdirSync(ASSETS_DIR, { recursive: true });
  for (const existing of fs.readdirSync(ASSETS_DIR)) {
    fs.rmSync(path.join(ASSETS_DIR, existing), { recursive: true, force: true });
  }
  const list = Array.isArray(files) ? files : [];
  let hasIndex = false;
  for (const f of list) {
    if (!f || !f.name) continue;
    const rel = path.basename(String(f.name));
    if (rel === 'index.html') hasIndex = true;
    fs.writeFileSync(path.join(ASSETS_DIR, rel), String(f.content || ''), 'utf8');
  }
  if (!hasIndex) {
    const htmlFile = list.find(f => f && f.lang === 'html');
    fs.writeFileSync(
      path.join(ASSETS_DIR, 'index.html'),
      htmlFile ? String(htmlFile.content || '') : '<!DOCTYPE html><html><head><meta charset="UTF-8"></head><body></body></html>',
      'utf8'
    );
  }
}

function runGradleBuild(opts) {
  return new Promise((resolve, reject) => {
    execFile('gradle', [
      'assembleRelease',
      `-PappName=${safeName(opts.appName, 'xamyday')}`,
      `-PpackageId=${safeName(opts.packageId, 'com.xamyday.app')}`,
      `-PversionName=${safeName(opts.versionName, '1.0.0')}`,
      `-PversionCode=${String(parseInt(opts.versionCode, 10) || 1)}`
    ], { cwd: TEMPLATE_DIR, maxBuffer: 1024 * 1024 * 10 }, (err, stdout, stderr) => {
      if (err) return reject(new Error(stderr || stdout || err.message));
      resolve();
    });
  });
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'POST' && req.url === '/api/build-apk') {
    try {
      const raw = await readBody(req);
      const payload = JSON.parse(raw || '{}');
      const system = payload.system || {};

      writeAssets(payload.files);
      await ensureKeystore(system.appName);
      await runGradleBuild(system);

      const apkDir = path.join(TEMPLATE_DIR, 'app', 'build', 'outputs', 'apk', 'release');
      const apkFile = fs.readdirSync(apkDir).find(n => n.endsWith('.apk'));
      if (!apkFile) {
        return sendJson(res, 500, { error: 'لم يتم العثور على ملف APK بعد البناء.' });
      }

      const fullPath = path.join(apkDir, apkFile);
      const outName = safeName(system.packageId || system.appName, 'app') + '.apk';
      res.writeHead(200, {
        'Content-Type': 'application/vnd.android.package-archive',
        'Content-Disposition': `attachment; filename="${outName}"`
      });
      fs.createReadStream(fullPath).pipe(res);
    } catch (e) {
      sendJson(res, 500, { error: e.message || 'فشل بناء ملف APK.' });
    }
    return;
  }

  // Static files
  const urlPath = (req.url || '/').split('?')[0];
  const rel = urlPath === '/' ? 'index.html' : urlPath.replace(/^\/+/, '');
  const filePath = path.join(ROOT, rel);

  if (!filePath.startsWith(ROOT) || !fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
    res.writeHead(404);
    res.end('Not found');
    return;
  }

  const ext = path.extname(filePath).toLowerCase();
  res.writeHead(200, { 'Content-Type': MIME[ext] || 'application/octet-stream' });
  fs.createReadStream(filePath).pipe(res);
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`Local APK Builder running at http://127.0.0.1:${PORT}`);
});
