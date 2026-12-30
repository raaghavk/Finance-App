'use strict';

/**
 * Copy the same static web app Capacitor loads in the native WebView.
 * Does not copy API routes, scripts, or native project folders.
 */
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const dest = path.join(root, 'www');

const FILES = [
  'index.html',
  'Zenith.html',
  'app.jsx',
  'state.js',
  'ios-frame.jsx',
  'manifest.webmanifest',
];

const DIRS = ['components', 'lib', 'icons', 'vendor', 'assets'];
const SKIP_DIR_NAMES = new Set(['server']);

function copyFile(src, dst) {
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.copyFileSync(src, dst);
}

function copyDir(src, dst) {
  fs.mkdirSync(dst, { recursive: true });
  for (const ent of fs.readdirSync(src, { withFileTypes: true })) {
    if (SKIP_DIR_NAMES.has(ent.name)) continue;
    const from = path.join(src, ent.name);
    const to = path.join(dst, ent.name);
    if (ent.isDirectory()) copyDir(from, to);
    else copyFile(from, to);
  }
}

fs.rmSync(dest, { recursive: true, force: true });
fs.mkdirSync(dest, { recursive: true });

for (const file of FILES) {
  const src = path.join(root, file);
  if (!fs.existsSync(src)) throw new Error('missing ' + file);
  copyFile(src, path.join(dest, file));
}

for (const dir of DIRS) {
  const src = path.join(root, dir);
  if (!fs.existsSync(src)) throw new Error('missing ' + dir);
  copyDir(src, path.join(dest, dir));
}

const modelDest = path.join(dest, 'vendor', 'tinyasr', 'models');
const modelSrcs = [
  path.join(root, 'vendor', 'tinyasr', 'models'),
  '/tmp/tinyasr-models',
];
const wanted = ['hi-mr-ur.tzf.gz', 'en-ru-uk.tzf.gz', 'silero_vad.onnx.gz'];
wanted.forEach((name) => {
  const already = path.join(modelDest, name);
  if (fs.existsSync(already)) return;
  for (var i = 0; i < modelSrcs.length; i++) {
    const src = path.join(modelSrcs[i], name);
    if (fs.existsSync(src)) {
      copyFile(src, already);
      break;
    }
  }
});

const index = fs.readFileSync(path.join(dest, 'index.html'), 'utf8');
if (!index.includes('capacitor-bridge.js')) {
  throw new Error('www/index.html must load lib/capacitor-bridge.js');
}

// Capacitor WKWebView serves .wav as a non-HTTP media response (fetch status 0).
// Copy clips as .bin (octet-stream, HTTP 200) and embed base64 in clips.json.
const voiceDir = path.join(dest, 'assets', 'voice');
const clipsPath = path.join(voiceDir, 'clips.json');
if (fs.existsSync(clipsPath)) {
  const clips = JSON.parse(fs.readFileSync(clipsPath, 'utf8'));
  clips.forEach((clip) => {
    const wavPath = path.join(dest, clip.file);
    if (!fs.existsSync(wavPath)) return;
    fs.copyFileSync(wavPath, wavPath.replace(/\.wav$/i, '.bin'));
    clip.wavBase64 = fs.readFileSync(wavPath).toString('base64');
  });
  fs.writeFileSync(clipsPath, JSON.stringify(clips));
}

const bundled = wanted.filter((n) => fs.existsSync(path.join(modelDest, n)));
console.log('prepared Capacitor webDir:', dest, bundled.length ? ('asr packs: ' + bundled.join(', ')) : '(asr packs download at runtime)');
module.exports = { dest, FILES, DIRS };
