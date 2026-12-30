'use strict';

const assert = require('assert');
const fs = require('fs');
const path = require('path');
const parse = require('../lib/parse-expense');

const root = path.join(__dirname, '..');

function magic(rel, bytes) {
  const buf = fs.readFileSync(path.join(root, rel));
  assert.ok(buf.length > 100, rel + ' too small');
  assert.deepStrictEqual(Array.from(buf.slice(0, bytes.length)), bytes, rel + ' magic');
  return buf;
}

magic('vendor/tinyasr/tinyasr.wasm', [0x00, 0x61, 0x73, 0x6d]);
magic('vendor/tinyasr/tinyasr-relaxed.wasm', [0x00, 0x61, 0x73, 0x6d]);
assert.ok(fs.existsSync(path.join(root, 'vendor/tinyasr/LICENSE')));
assert.match(fs.readFileSync(path.join(root, 'vendor/tinyasr/LICENSE'), 'utf8'), /Apache License/);

const clips = JSON.parse(fs.readFileSync(path.join(root, 'assets/voice/clips.json'), 'utf8'));
assert.strictEqual(clips.length, 3);
clips.forEach(function (c) {
  const wav = magic(c.file, [0x52, 0x49, 0x46, 0x46]);
  assert.strictEqual(wav.toString('ascii', 8, 12), 'WAVE');
  const parsed = parse.parseVoiceExpense(c.expect);
  assert.ok(parsed.amount > 0, c.id + ' expected phrase should parse');
  assert.strictEqual(parsed.categoryId, 'fuel', c.id);
  assert.strictEqual(parsed.payment, 'Cash', c.id);
});

const worker = fs.readFileSync(path.join(root, 'lib/tinyasr-worker.js'), 'utf8');
assert.match(worker, /tinyasr_load/);
assert.match(worker, /tinyasr_file_new/);
const engine = fs.readFileSync(path.join(root, 'lib/tinyasr-engine.js'), 'utf8');
assert.match(engine, /huggingface\.co\/TelegramMessenger\/TinyASR/);
assert.match(engine, /hi-mr-ur\.tzf\.gz/);
assert.match(engine, /en-ru-uk\.tzf\.gz/);
assert.match(engine, /CACHE_NAME/);
assert.match(engine, /huggingface\\.co\/i\.test/);
const voice = fs.readFileSync(path.join(root, 'components/VoiceScan.jsx'), 'utf8');
assert.match(voice, /loadClipBytes/);
assert.match(voice, /wavBase64/);

console.log('ok — tinyasr wasm, license, wav clips, engine urls');
