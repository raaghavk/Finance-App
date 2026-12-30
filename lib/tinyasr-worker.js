/* TinyASR recognition worker (Apache-2.0, dkaraush/tinyasr). Single-thread WASM. */
/* global TinyASRWorker */
'use strict';

var MEM = null;
var x = null;
var vad = null;
var models = {};
var session = 0;
var sessionModel = 0;
var BEAM = 1;

function mem() {
  return new Uint8Array(MEM.buffer);
}

function str(p) {
  if (!p) return null;
  var m = mem();
  var e = p;
  while (m[e]) e++;
  return new TextDecoder().decode(m.slice(p, e));
}

function putBytes(b) {
  var p = x.tinyasr_alloc(b.length);
  mem().set(b, p);
  return [p, b.length];
}

function cstr(s) {
  return putBytes(new TextEncoder().encode(String(s || '') + '\0'));
}

function freePair(pair) {
  x.tinyasr_dealloc(pair[0], pair[1]);
}

function withPcm(a, fn) {
  var p = x.tinyasr_alloc(a.length * 4);
  new Float32Array(MEM.buffer, p, a.length).set(a);
  try {
    return fn(p);
  } finally {
    x.tinyasr_dealloc(p, a.length * 4);
  }
}

function instantiate(wasm) {
  var now = function () { return performance.now() / 1000; };
  var mod = wasm instanceof WebAssembly.Module ? wasm : new WebAssembly.Module(wasm);
  var ex = new WebAssembly.Instance(mod, { env: { now: now } }).exports;
  MEM = ex.memory;
  x = ex;
  return Promise.resolve(ex);
}

function loadModel(file, buf) {
  if (models[file]) return;
  var a = putBytes(new Uint8Array(buf));
  var v = putBytes(vad);
  var err = x.tinyasr_alloc(256);
  mem()[err] = 0;
  var m = x.tinyasr_load(a[0], a[1], v[0], v[1], err, 256);
  freePair(a);
  freePair(v);
  var e = str(err);
  x.tinyasr_dealloc(err, 256);
  if (!m) throw new Error(e || ('could not load ' + file));
  models[file] = m;
}

function createHandle(make, lang) {
  var l = cstr(lang || '');
  var err = x.tinyasr_alloc(512);
  mem()[err] = 0;
  var p = make(l[0], err, 512);
  var e = str(err);
  freePair(l);
  x.tinyasr_dealloc(err, 512);
  if (!p) throw new Error(e || 'could not start recognition');
  return p;
}

function joinWords(words) {
  if (!words || !words.length) return '';
  var out = '';
  for (var i = 0; i < words.length; i++) {
    var w = words[i];
    var t = w && w.text != null ? String(w.text) : String(w || '');
    if (!t || t === '\n' || t === '\n\n') {
      if (t) out += t;
      continue;
    }
    if (out && !(w && w.join)) out += ' ';
    out += t;
  }
  return out.replace(/\s+/g, ' ').trim();
}

function stopSession() {
  if (!session) return '';
  var raw = str(x.tinyasr_session_finish(session));
  x.tinyasr_session_free(session);
  session = 0;
  sessionModel = 0;
  var text = '';
  try {
    var ev = JSON.parse(raw || '[]');
    var words = [];
    (ev || []).forEach(function (e) {
      if (e && (e.type === 'commit' || e.type === 'replace') && e.words) {
        if (e.type === 'replace') words = e.words.slice();
        else words = words.concat(e.words);
      }
    });
    text = joinWords(words);
  } catch (err) {
    text = '';
  }
  return text;
}

onmessage = function (ev) {
  var msg = ev.data || {};
  Promise.resolve().then(function () {
    if (msg.type === 'init') {
      vad = new Uint8Array(msg.vad);
      return instantiate(msg.wasm).then(function () {
        postMessage({ type: 'ready' });
      });
    }
    if (msg.type === 'model') {
      var t0 = performance.now();
      loadModel(msg.file, msg.buf);
      postMessage({ type: 'loaded', file: msg.file, ms: performance.now() - t0 });
      return;
    }
    if (msg.type === 'start') {
      stopSession();
      sessionModel = models[msg.file];
      if (!sessionModel) throw new Error('model not loaded: ' + msg.file);
      session = createHandle(function (l, err, n) {
        return x.tinyasr_session_new(sessionModel, l, x.tinyasr_clock(), BEAM, 0, err, n);
      }, msg.lang);
      return;
    }
    if (msg.type === 'audio') {
      if (!session) return;
      var chunk = msg.x;
      var raw = str(withPcm(chunk, function (p) { return x.tinyasr_session_push(session, p, chunk.length); }));
      var partial = '';
      try {
        var events = JSON.parse(raw || '[]') || [];
        var words = [];
        events.forEach(function (e) {
          if (e.type === 'partial') words = (e.open || []).concat(e.tail || []);
          if (e.type === 'commit' && e.words) words = words.concat(e.words);
        });
        partial = joinWords(words);
      } catch (err) { /* ignore */ }
      if (partial) postMessage({ type: 'partial', text: partial });
      return;
    }
    if (msg.type === 'stop') {
      var text = stopSession();
      postMessage({ type: 'stopped', text: text });
      return;
    }
    if (msg.type === 'file') {
      stopSession();
      var t1 = performance.now();
      var pcm = msg.x;
      var totalSec = pcm.length / 16000;
      var mptr = models[msg.file];
      if (!mptr) throw new Error('model not loaded: ' + msg.file);
      var f = createHandle(function (l, err, n) {
        return x.tinyasr_file_new(mptr, l, BEAM, err, n);
      }, msg.lang);
      var words = [];
      var drain = function () {
        for (;;) {
          var r = x.tinyasr_file_next(f);
          if (!r) break;
          var piece = JSON.parse(str(r) || '[]') || [];
          words = words.concat(piece);
          var pos = x.tinyasr_file_position(f);
          postMessage({
            type: 'progress',
            done: totalSec > 0 ? Math.min(1, pos / totalSec) : 1
          });
        }
      };
      var off = 0;
      while (off < pcm.length) {
        var end = Math.min(off + 80000, pcm.length);
        var ch = pcm.subarray(off, end);
        withPcm(ch, function (p) { x.tinyasr_file_push(f, p, ch.length); });
        drain();
        off = end;
      }
      x.tinyasr_file_finish(f);
      drain();
      var lang = str(x.tinyasr_file_lang(f));
      x.tinyasr_file_free(f);
      var ms = performance.now() - t1;
      postMessage({
        type: 'filedone',
        text: joinWords(words),
        lang: lang,
        ms: ms,
        rtf: totalSec > 0 ? (ms / 1000) / totalSec : 0
      });
    }
  }).catch(function (err) {
    postMessage({ type: 'error', text: String(err && err.message ? err.message : err) });
  });
};
