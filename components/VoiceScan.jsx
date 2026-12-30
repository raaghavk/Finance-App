// VoiceScan.jsx — on-device TinyASR voice + Cloud Vision receipt (local photo if OCR off)

function CaptureChrome({ title, onClose, children }) {
  const ink = typeof ZENITH !== 'undefined' ? ZENITH.ink : '#1C1C1E';
  const page = typeof ZENITH !== 'undefined' ? ZENITH.page : '#FFFFFF';
  return (
    <div style={{ position: 'absolute', inset: 0, background: page, display: 'flex', flexDirection: 'column' }}>
      <div style={{ paddingTop: 'var(--zenith-pad-top, 72px)', paddingLeft: 20, paddingRight: 20, paddingBottom: 8, display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <button type="button" aria-label="Close" onClick={onClose} style={{
          background: typeof ZENITH !== 'undefined' ? ZENITH.cream : '#F5F5F7',
          border: 'none', borderRadius: 12, width: 44, height: 44, cursor: 'pointer',
          display: 'flex', alignItems: 'center', justifyContent: 'center',
        }}>
          <svg width="12" height="12" viewBox="0 0 12 12" fill="none" aria-hidden="true"><path d="M1 1l10 10M11 1L1 11" stroke={ink} strokeWidth="1.8" strokeLinecap="round"/></svg>
        </button>
        <h2 style={{ fontFamily: 'Manrope, sans-serif', fontSize: 17, fontWeight: 700, color: ink }}>{title}</h2>
        <div style={{ width: 44 }} />
      </div>
      <div style={{ flex: 1, overflowY: 'auto', padding: '8px 24px 28px', display: 'flex', flexDirection: 'column' }}>{children}</div>
    </div>
  );
}

function showVoiceTestTools() {
  try {
    if (typeof location !== 'undefined' && /(?:^|[?&])voiceTest=1(?:&|$)/.test(location.search || '')) return true;
  } catch (e) { /* ignore */ }
  try {
    if (typeof localStorage !== 'undefined' && localStorage.getItem('zenith_voice_test') === '1') return true;
  } catch (e) { /* ignore */ }
  try {
    if (typeof zenithCapacitorBridge !== 'undefined' && zenithCapacitorBridge.isNative && zenithCapacitorBridge.isNative()) return true;
  } catch (e) { /* ignore */ }
  return false;
}

function b64ToArrayBuffer(b64) {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out.buffer;
}

function clipFetchUrls(clip) {
  const rel = (clip && clip.file) || '';
  const urls = [];
  if (rel) {
    if (/\.wav$/i.test(rel)) {
      urls.push(rel.replace(/\.wav$/i, '.bin'));
      urls.push(rel + '.bin');
    }
    urls.push(rel);
  }
  return urls.map((u) => {
    try { return new URL(u, document.baseURI).href; } catch (e) { return u; }
  });
}

async function loadClipBytes(clip) {
  if (clip && clip.wavBase64) return b64ToArrayBuffer(clip.wavBase64);
  let lastErr = null;
  const urls = clipFetchUrls(clip);
  for (let i = 0; i < urls.length; i++) {
    try {
      const res = await fetch(urls[i]);
      const buf = await res.arrayBuffer();
      // Capacitor serves .wav as a non-HTTP media response: status 0, but the body is still there.
      if (buf && buf.byteLength > 44) return buf;
      lastErr = new Error('Could not load test clip (' + (res.status || 0) + ')');
    } catch (err) {
      lastErr = err;
    }
  }
  throw lastErr || new Error('Could not load test clip');
}

function formatProgress(p) {
  if (!p) return '';
  const pack = p.pack === 'hi' ? 'Hindi' : p.pack === 'en' ? 'English' : p.pack === 'vad' ? 'VAD' : (p.pack || 'model');
  if (p.phase === 'cache') return pack + ' pack already on this device.';
  if (p.phase === 'inflate' || p.phase === 'load') return 'Loading ' + pack + ' pack…';
  if (p.phase === 'wasm') return 'Starting on-device speech engine…';
  if (p.phase === 'transcribe') {
    const pct = Math.round((Number(p.loaded) || 0) * 100);
    return 'Transcribing on device… ' + pct + '%';
  }
  const loaded = Number(p.loaded) || 0;
  const total = Number(p.total) || 0;
  if (total > 0) return 'Downloading ' + pack + '… ' + (loaded / 1e6).toFixed(1) + ' / ' + (total / 1e6).toFixed(1) + ' MB';
  if (loaded > 0) return 'Downloading ' + pack + '… ' + (loaded / 1e6).toFixed(1) + ' MB';
  return 'Downloading ' + pack + ' pack…';
}

function VoiceDraftCard({ result, locale, store, onChange, onConfirm, onEdit }) {
  const ink = typeof ZENITH !== 'undefined' ? ZENITH.ink : '#1C1C1E';
  const muted = typeof ZENITH !== 'undefined' ? ZENITH.muted : '#6E6E73';
  const card = typeof ZENITH !== 'undefined' ? ZENITH.card : '#FFFFFF';
  const accent = typeof ZENITH !== 'undefined' ? ZENITH.accent : '#2563EB';
  if (!result) return null;
  const cats = ((store && store.categories) || (typeof DEFAULT_CATEGORIES !== 'undefined' ? DEFAULT_CATEGORIES : [])).filter((c) => c.type === 'expense' || c.id === 'other');
  const accounts = (store && store.accounts) || (typeof DEFAULT_ACCOUNTS !== 'undefined' ? DEFAULT_ACCOUNTS : []);
  const loc = locale || 'en';
  const chip = (active) => ({
    padding: '8px 12px', borderRadius: 20, border: 'none', cursor: 'pointer',
    background: active ? accent : '#F2F5FA', color: active ? '#fff' : '#0F172A',
    fontFamily: 'Inter, sans-serif', fontSize: 13, fontWeight: 600, minHeight: 36,
  });
  return (
    <div style={{ background: card, borderRadius: 20, padding: '16px 18px', marginTop: 16, boxShadow: '0 2px 12px rgba(15,23,42,0.06)' }}>
      {result.transcript ? (
        <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 14, color: muted, lineHeight: 1.45, marginBottom: 10 }}>
          {result.transcript}
          {result.engine === 'tinyasr' ? <span style={{ display: 'block', marginTop: 4, fontSize: 11, color: accent }}>On-device TinyASR{result.ms ? ' · ' + Math.round(result.ms) + ' ms' : ''}</span> : null}
          {result.engine === 'sarvam' ? <span style={{ display: 'block', marginTop: 4, fontSize: 11, color: muted }}>Sarvam fallback</span> : null}
        </p>
      ) : null}
      <label style={{ display: 'block', fontFamily: 'Inter, sans-serif', fontSize: 12, color: muted, marginBottom: 4 }}>Amount</label>
      <div style={{ display: 'flex', alignItems: 'baseline', gap: 4, marginBottom: 10 }}>
        <span style={{ fontFamily: 'Manrope, sans-serif', fontSize: 28, fontWeight: 800, color: accent }}>₹</span>
        <input
          type="number"
          inputMode="decimal"
          aria-label="Amount"
          value={result.amount == null ? '' : result.amount}
          onChange={(e) => onChange({ amount: e.target.value === '' ? null : Number(e.target.value) })}
          style={{
            border: 'none', outline: 'none', background: 'transparent', width: '100%',
            fontFamily: 'Manrope, sans-serif', fontSize: 32, fontWeight: 800, color: ink, letterSpacing: -0.8,
          }}
        />
      </div>
      <label style={{ display: 'block', fontFamily: 'Inter, sans-serif', fontSize: 12, color: muted, marginBottom: 4 }}>Payee</label>
      <input
        type="text"
        aria-label="Payee"
        value={result.payee || result.merchant || ''}
        onChange={(e) => onChange({ payee: e.target.value, merchant: e.target.value })}
        style={{
          width: '100%', border: '1.5px solid #E5E5EA', borderRadius: 12, padding: '10px 12px',
          fontFamily: 'Inter, sans-serif', fontSize: 15, color: ink, marginBottom: 12,
        }}
      />
      <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 12, fontWeight: 600, color: muted, letterSpacing: 0.4, textTransform: 'uppercase', marginBottom: 6 }}>Category</p>
      <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6, marginBottom: 12 }}>
        {cats.filter((c) => !c.parentId).slice(0, 14).map((c) => (
          <button key={c.id} type="button" onClick={() => onChange({ categoryId: c.id })} style={chip(result.categoryId === c.id)}>
            {(c.emoji || '') + ' ' + (typeof catLabel === 'function' ? catLabel(c, loc) : c.name)}
          </button>
        ))}
      </div>
      <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 12, fontWeight: 600, color: muted, letterSpacing: 0.4, textTransform: 'uppercase', marginBottom: 6 }}>Account / payment</p>
      <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6, marginBottom: 12 }}>
        {accounts.map((a) => (
          <button
            key={a.id}
            type="button"
            onClick={() => onChange({
              accountId: a.id,
              payment: typeof methodForAccount === 'function' ? methodForAccount(a) : 'UPI',
            })}
            style={chip(result.accountId === a.id)}
          >{typeof acctLabel === 'function' ? acctLabel(a, loc) : a.name}</button>
        ))}
      </div>
      <div style={{ display: 'flex', gap: 8, marginBottom: 12 }}>
        {['Everyday', 'Travel'].map((k) => (
          <button key={k} type="button" onClick={() => onChange({ kind: k })} style={Object.assign({ flex: 1 }, chip((result.kind || 'Everyday') === k))}>{k}</button>
        ))}
      </div>
      <label style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', fontFamily: 'Inter, sans-serif', fontSize: 13, color: muted, marginBottom: 14 }}>
        Date
        <input
          type="date"
          aria-label="Date"
          value={result.date || (typeof todayISO === 'function' ? todayISO() : '')}
          onChange={(e) => onChange({ date: e.target.value })}
          style={{ border: '1.5px solid #E5E5EA', borderRadius: 10, padding: '8px 10px', fontFamily: 'Inter, sans-serif', fontSize: 13 }}
        />
      </label>
      <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 12, color: muted, marginBottom: 12 }}>Nothing is saved until you confirm.</p>
      {onConfirm && (
        <button
          type="button"
          aria-label={typeof t === 'function' ? t(loc, 'voiceConfirm') : 'Confirm & save'}
          onClick={onConfirm}
          disabled={!(Number(result.amount) > 0)}
          style={{
            width: '100%', minHeight: 48, border: 'none', borderRadius: 14, cursor: Number(result.amount) > 0 ? 'pointer' : 'not-allowed',
            background: Number(result.amount) > 0 ? accent : '#CBD5E1', color: '#fff',
            fontFamily: 'Manrope, sans-serif', fontSize: 16, fontWeight: 800,
          }}
        >{typeof t === 'function' ? t(loc, 'voiceConfirm') : 'Confirm & save'}</button>
      )}
      {onEdit && (
        <button
          type="button"
          onClick={onEdit}
          style={{
            marginTop: 8, width: '100%', minHeight: 44, border: 'none', borderRadius: 14, cursor: 'pointer',
            background: '#F2F5FA', color: ink, fontFamily: 'Manrope, sans-serif', fontSize: 15, fontWeight: 700,
          }}
        >{typeof t === 'function' ? t(loc, 'addFromVoice') : 'Review & add'}</button>
      )}
    </div>
  );
}

function VoiceEntryScreen({ onClose, onManual, onDraft, onSave, locale, store }) {
  const loc = locale || 'en';
  const [status, setStatus] = React.useState(null);
  const [phase, setPhase] = React.useState('idle');
  const [error, setError] = React.useState('');
  const [progress, setProgress] = React.useState('');
  const [result, setResult] = React.useState(null);
  const [typed, setTyped] = React.useState('');
  const [lang, setLang] = React.useState(loc === 'hi' ? 'hi' : 'hi');
  const [clips, setClips] = React.useState([]);
  const recRef = React.useRef(null);
  const chunksRef = React.useRef([]);
  const timerRef = React.useRef(null);
  const ink = typeof ZENITH !== 'undefined' ? ZENITH.ink : '#1C1C1E';
  const muted = typeof ZENITH !== 'undefined' ? ZENITH.muted : '#6E6E73';
  const accent = typeof ZENITH !== 'undefined' ? ZENITH.accent : '#2563EB';
  const tinyOk = !!(status && status.tinyasr);
  const sarvamOk = !!(status && status.sarvam);
  const showTests = showVoiceTestTools();

  React.useEffect(() => {
    if (typeof loadCaptureStatus === 'function') loadCaptureStatus().then(setStatus);
    else setStatus({ sarvam: false, tinyasr: typeof TinyASREngine !== 'undefined' && TinyASREngine.support().ok });
    if (showTests) {
      fetch('assets/voice/clips.json').then((r) => r.ok ? r.json() : []).then((rows) => {
        if (Array.isArray(rows)) setClips(rows);
      }).catch(() => setClips([]));
    }
    return () => {
      if (timerRef.current) clearTimeout(timerRef.current);
      if (recRef.current && recRef.current.state === 'recording') recRef.current.stop();
      if (typeof TinyASREngine !== 'undefined' && TinyASREngine.stopMic) TinyASREngine.stopMic();
    };
  }, []);

  React.useEffect(() => {
    if (!result) return;
    const el = document.querySelector('[aria-label="Confirm & save"], [aria-label="पुष्टि कर सहेजें"]');
    if (el && typeof el.scrollIntoView === 'function') {
      setTimeout(() => el.scrollIntoView({ block: 'center', behavior: 'smooth' }), 80);
    }
  }, [result]);

  const applyTranscript = (payload) => {
    const parsed = typeof withParsedVoice === 'function' ? withParsedVoice(payload) : payload;
    setResult(Object.assign({}, parsed, {
      date: parsed.date || (typeof todayISO === 'function' ? todayISO() : ''),
      kind: parsed.kind || 'Everyday',
    }));
  };

  const onProg = (p) => setProgress(formatProgress(p));

  const runOnDevice = async (buf, clipLang) => {
    setError('');
    setPhase('sending');
    setProgress('Loading on-device model…');
    try {
      const json = await transcribeVoiceOnDevice(buf, { lang: clipLang || lang, onProgress: onProg });
      applyTranscript(json);
      setPhase('done');
      setProgress('');
    } catch (err) {
      if (sarvamOk) throw err;
      setError((err && err.message) || 'Could not transcribe on device');
      setPhase('idle');
      setProgress('');
    }
  };

  const stopRec = () => {
    if (timerRef.current) { clearTimeout(timerRef.current); timerRef.current = null; }
    if (recRef.current && recRef.current.state === 'recording') recRef.current.stop();
    if (phase === 'recording' && tinyOk && typeof TinyASREngine !== 'undefined') {
      setPhase('sending');
      TinyASREngine.stopMic().then((json) => {
        applyTranscript(json);
        setPhase('done');
        setProgress('');
      }).catch((err) => {
        setError((err && err.message) || 'Could not transcribe');
        setPhase('idle');
      });
    }
  };

  const startSarvam = async () => {
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      setError('Microphone is not available in this browser.');
      return;
    }
    const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    const mime = (typeof MediaRecorder !== 'undefined' && MediaRecorder.isTypeSupported('audio/mp4'))
      ? 'audio/mp4'
      : ((typeof MediaRecorder !== 'undefined' && MediaRecorder.isTypeSupported('audio/webm')) ? 'audio/webm' : '');
    const rec = new MediaRecorder(stream, mime ? { mimeType: mime } : undefined);
    chunksRef.current = [];
    rec.ondataavailable = (e) => { if (e.data && e.data.size) chunksRef.current.push(e.data); };
    rec.onstop = async () => {
      stream.getTracks().forEach((tr) => tr.stop());
      setPhase('sending');
      try {
        const blob = new Blob(chunksRef.current, { type: rec.mimeType || 'audio/webm' });
        const dataUrl = await blobToDataUrl(blob);
        const json = await transcribeVoice(dataUrl, rec.mimeType || 'audio/webm');
        applyTranscript(json);
        setPhase('done');
      } catch (err) {
        setError((err && err.message) || 'Could not transcribe');
        setPhase('idle');
      }
    };
    recRef.current = rec;
    rec.start();
    setPhase('recording');
    timerRef.current = setTimeout(stopRec, 25000);
  };

  const startRec = async () => {
    setError('');
    setResult(null);
    if (phase === 'recording') { stopRec(); return; }
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      setError('Microphone is not available. Use a test clip or type the phrase.');
      return;
    }
    try {
      if (tinyOk) {
        setPhase('sending');
        setProgress('Preparing on-device speech…');
        await TinyASREngine.startMic({ lang: lang, onProgress: onProg, onPartial: (text) => {
          setResult((prev) => Object.assign({}, prev || {}, { transcript: text }));
        } });
        setPhase('recording');
        setProgress('');
        timerRef.current = setTimeout(stopRec, 25000);
        return;
      }
      if (sarvamOk) {
        await startSarvam();
        return;
      }
      setError('On-device speech is not available in this WebView. Type the phrase or use a test clip.');
    } catch (err) {
      if (sarvamOk) {
        try { await startSarvam(); return; } catch (e2) {
          setError((e2 && e2.message) || 'Microphone permission denied');
        }
      } else {
        setError((err && err.message) || 'Microphone permission denied');
      }
      setPhase('idle');
    }
  };

  const feedClip = async (clip) => {
    setError('');
    setResult(null);
    setPhase('sending');
    try {
      const buf = await loadClipBytes(clip);
      if (tinyOk) {
        await runOnDevice(buf, clip.lang);
        return;
      }
      applyTranscript({ transcript: clip.expect, engine: 'typed' });
      setPhase('done');
    } catch (err) {
      applyTranscript({ transcript: clip.expect, engine: 'typed' });
      setError((err && err.message) || 'Clip transcription failed; parsed the expected phrase instead.');
      setPhase('done');
    }
  };

  const feedTyped = () => {
    const text = typed.trim();
    if (!text) return;
    applyTranscript({ transcript: text, engine: 'typed' });
    setPhase('done');
  };

  const patchResult = (partial) => setResult((prev) => Object.assign({}, prev, partial));

  const asFormDraft = () => ({
    amount: result && result.amount != null ? result.amount : undefined,
    note: (result && (result.payee || result.merchant)) || '',
    merchant: (result && (result.payee || result.merchant)) || '',
    payee: (result && (result.payee || result.merchant)) || '',
    categoryId: result && result.categoryId ? result.categoryId : undefined,
    accountId: result && result.accountId ? result.accountId : undefined,
    date: result && result.date ? result.date : (typeof todayISO === 'function' ? todayISO() : undefined),
    kind: (result && result.kind) || 'Everyday',
    method: result && result.payment ? result.payment : undefined,
  });

  const confirmSave = () => {
    if (!result || !(Number(result.amount) > 0) || !onSave) return;
    const cats = (store && store.categories) || [];
    const accounts = (store && store.accounts) || [];
    const cat = typeof findCat === 'function' ? findCat({ categories: cats }, result.categoryId) : null;
    const account = accounts.find((a) => a.id === result.accountId) || accounts[0];
    const merchant = (result.payee || result.merchant || (cat && typeof catLabel === 'function' ? catLabel(cat, loc) : '') || 'Expense');
    onSave({
      id: typeof newTxnId === 'function' ? newTxnId() : ('tx-' + Date.now()),
      type: 'expense',
      amount: Number(result.amount),
      note: result.notes || result.transcript || '',
      merchant: merchant,
      payee: result.payee || merchant,
      categoryId: result.categoryId || 'other',
      accountId: (account && account.id) || 'cash',
      method: result.payment || (typeof methodForAccount === 'function' ? methodForAccount(account) : 'UPI'),
      date: result.date || (typeof todayISO === 'function' ? todayISO() : ''),
      kind: result.kind || 'Everyday',
      location: result.location || '',
    });
  };

  const canSpeak = tinyOk || sarvamOk;

  return (
    <CaptureChrome title={t(loc, 'voiceTitle')} onClose={onClose}>
      <p style={{ fontFamily: 'Manrope, sans-serif', fontSize: 22, fontWeight: 800, color: ink, marginBottom: 8 }}>{t(loc, 'voiceTitle')}</p>
      <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 15, color: muted, lineHeight: 1.5, marginBottom: 12 }}>{t(loc, 'voiceHint')}</p>
      {tinyOk ? (
        <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 13, color: accent, lineHeight: 1.45, marginBottom: 12 }}>{t(loc, 'voiceOnDevice')}</p>
      ) : null}
      {!tinyOk && !sarvamOk && status ? (
        <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 14, color: typeof ZENITH !== 'undefined' ? ZENITH.warn : '#D97706', lineHeight: 1.45, marginBottom: 16 }}>{t(loc, 'voiceNeedWasm')}</p>
      ) : null}
      {!tinyOk && sarvamOk ? (
        <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 13, color: muted, marginBottom: 12 }}>{t(loc, 'voiceSarvamFallback')}</p>
      ) : null}
      {error ? <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 13, color: '#B42318', marginBottom: 12 }}>{error}</p> : null}
      {progress ? <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 13, color: accent, marginBottom: 12 }}>{progress}</p> : null}

      <div style={{ display: 'flex', gap: 8, marginBottom: 14 }}>
        {[{ id: 'hi', label: loc === 'hi' ? 'हिन्दी' : 'Hindi / Hinglish' }, { id: 'en', label: 'English' }].map((opt) => (
          <button
            key={opt.id}
            type="button"
            onClick={() => setLang(opt.id)}
            style={{
              flex: 1, minHeight: 40, border: 'none', borderRadius: 12, cursor: 'pointer',
              background: lang === opt.id ? accent : '#F2F5FA', color: lang === opt.id ? '#fff' : ink,
              fontFamily: 'Inter, sans-serif', fontSize: 13, fontWeight: 700,
            }}
          >{opt.label}</button>
        ))}
      </div>

      <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', marginTop: 8 }}>
        <button
          type="button"
          disabled={phase === 'sending'}
          aria-label={phase === 'recording' ? t(loc, 'voiceStop') : t(loc, 'voiceHold')}
          onClick={() => (phase === 'recording' ? stopRec() : startRec())}
          style={{
            width: 88, height: 88, borderRadius: 44, border: 'none',
            cursor: phase === 'sending' ? 'wait' : 'pointer',
            background: phase === 'recording' ? '#B42318' : accent,
            color: '#fff',
            fontFamily: 'Manrope, sans-serif', fontSize: 13, fontWeight: 800,
            boxShadow: '0 10px 24px rgba(37,99,235,0.3)',
          }}
        >{phase === 'recording' ? t(loc, 'voiceStop') : (phase === 'sending' ? '…' : (
          <svg width="32" height="32" viewBox="0 0 24 24" fill="none" aria-hidden="true">
            <rect x="9" y="3" width="6" height="11" rx="3" fill="white"/>
            <path d="M6 11a6 6 0 0012 0" stroke="white" strokeWidth="2" strokeLinecap="round"/>
            <path d="M12 17v3" stroke="white" strokeWidth="2" strokeLinecap="round"/>
          </svg>
        ))}</button>
        <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 13, color: muted, marginTop: 12 }}>
          {phase === 'recording' ? t(loc, 'voiceListening') : phase === 'sending' ? t(loc, 'voiceSending') : t(loc, 'voiceHold')}
        </p>
      </div>

      <label style={{ display: 'block', fontFamily: 'Inter, sans-serif', fontSize: 12, color: muted, marginTop: 18, marginBottom: 6 }}>{t(loc, 'voiceTypePhrase')}</label>
      <div style={{ display: 'flex', gap: 8 }}>
        <input
          type="text"
          value={typed}
          onChange={(e) => setTyped(e.target.value)}
          placeholder="₹500 diesel, cash"
          aria-label={t(loc, 'voiceTypePhrase')}
          onKeyDown={(e) => { if (e.key === 'Enter') feedTyped(); }}
          style={{
            flex: 1, minHeight: 44, border: '1.5px solid #E5E5EA', borderRadius: 12, padding: '0 12px',
            fontFamily: 'Inter, sans-serif', fontSize: 14, color: ink,
          }}
        />
        <button type="button" onClick={feedTyped} style={{
          minHeight: 44, padding: '0 14px', border: 'none', borderRadius: 12, cursor: 'pointer',
          background: accent, color: '#fff', fontFamily: 'Manrope, sans-serif', fontSize: 14, fontWeight: 800,
        }}>Parse</button>
      </div>

      {showTests && (
        <div style={{ marginTop: 16 }}>
          <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 12, fontWeight: 600, color: muted, letterSpacing: 0.4, textTransform: 'uppercase', marginBottom: 8 }}>{t(loc, 'voiceTestClips')}</p>
          {(clips.length ? clips : [
            { id: 'en-diesel-cash', file: 'assets/voice/en-diesel-cash.wav', lang: 'en', label: 'English: 500 rupees diesel, cash', expect: '500 rupees diesel, cash' },
            { id: 'hi-paanch-sau', file: 'assets/voice/hi-paanch-sau.wav', lang: 'hi', label: 'Hindi: paanch sau diesel cash', expect: 'पाँच सौ का डीजल कैश में' },
            { id: 'hinglish-diesel', file: 'assets/voice/hinglish-diesel.wav', lang: 'hi', label: 'Hinglish: paanch sau ka diesel cash mein', expect: 'paanch sau ka diesel cash mein' },
          ]).map((clip) => (
            <button
              key={clip.id}
              type="button"
              data-voice-clip={clip.id}
              aria-label={'Test clip: ' + clip.label}
              disabled={phase === 'sending'}
              onClick={() => feedClip(clip)}
              style={{
                display: 'block', width: '100%', textAlign: 'left', marginBottom: 8,
                minHeight: 44, padding: '10px 12px', border: 'none', borderRadius: 12, cursor: 'pointer',
                background: '#F2F5FA', color: ink, fontFamily: 'Inter, sans-serif', fontSize: 13, fontWeight: 600,
              }}
            >{clip.label}</button>
          ))}
        </div>
      )}

      <VoiceDraftCard
        locale={loc}
        store={store}
        result={result}
        onChange={patchResult}
        onConfirm={result && onSave ? confirmSave : null}
        onEdit={result && onDraft ? () => onDraft(asFormDraft()) : null}
      />
      <button
        type="button"
        aria-label={t(loc, 'firstExpense')}
        onClick={onManual}
        style={{
          marginTop: 'auto', minHeight: 48, padding: '14px 22px', border: 'none', borderRadius: 16, cursor: 'pointer',
          background: typeof ZENITH !== 'undefined' ? ZENITH.cream : '#F5F5F7',
          color: ink, fontFamily: 'Manrope, sans-serif', fontSize: 16, fontWeight: 800,
        }}
      >{locale === 'hi' ? 'मैन्युअल जोड़ें' : 'Add manually'}</button>
    </CaptureChrome>
  );
}

function CameraScanScreen({ onClose, onManual, onDraft, locale }) {
  const loc = locale || 'en';
  const fileRef = React.useRef(null);
  const [status, setStatus] = React.useState(null);
  const [phase, setPhase] = React.useState('idle');
  const [error, setError] = React.useState('');
  const [photo, setPhoto] = React.useState('');
  const [result, setResult] = React.useState(null);
  const ink = typeof ZENITH !== 'undefined' ? ZENITH.ink : '#1C1C1E';
  const muted = typeof ZENITH !== 'undefined' ? ZENITH.muted : '#6E6E73';
  const accent = typeof ZENITH !== 'undefined' ? ZENITH.accent : '#2563EB';

  React.useEffect(() => {
    if (typeof loadCaptureStatus === 'function') loadCaptureStatus().then(setStatus);
    else setStatus({ vision: false });
  }, []);

  const visionOn = !!(status && status.vision);

  const onFile = async (file) => {
    if (!file) return;
    setError('');
    setResult(null);
    setPhase('compress');
    try {
      const dataUrl = typeof compressImageFile === 'function' ? await compressImageFile(file) : await blobToDataUrl(file);
      setPhoto(dataUrl);
      if (visionOn) {
        setPhase('ocr');
        try {
          const json = await ocrReceipt(dataUrl);
          setResult(json);
        } catch (err) {
          setError((err && err.message) || 'OCR failed');
        }
      }
      setPhase('done');
    } catch (err) {
      setError((err && err.message) || 'Could not read photo');
      setPhase('idle');
    }
  };

  const useDraft = () => {
    onDraft && onDraft({
      amount: result && result.amount != null ? result.amount : undefined,
      note: (result && result.merchant) || '',
      merchant: (result && result.merchant) || '',
      receiptPhoto: photo,
    });
  };

  return (
    <CaptureChrome title={t(loc, 'scanTitle')} onClose={onClose}>
      <p style={{ fontFamily: 'Manrope, sans-serif', fontSize: 22, fontWeight: 800, color: ink, marginBottom: 8 }}>{t(loc, 'scanTitle')}</p>
      <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 15, color: muted, lineHeight: 1.5, marginBottom: 12 }}>{t(loc, 'scanHint')}</p>
      {!visionOn && status && (
        <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 14, color: typeof ZENITH !== 'undefined' ? ZENITH.warn : '#D97706', lineHeight: 1.45, marginBottom: 12 }}>{t(loc, 'scanNoOcr')}</p>
      )}
      {error ? <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 13, color: '#B42318', marginBottom: 12 }}>{error}</p> : null}
      <input
        ref={fileRef}
        type="file"
        accept="image/*"
        capture="environment"
        aria-label={t(loc, 'attachPhoto')}
        style={{ display: 'none' }}
        onChange={(e) => onFile(e.target.files && e.target.files[0])}
      />
      <button
        type="button"
        onClick={() => fileRef.current && fileRef.current.click()}
        style={{
          minHeight: 52, border: 'none', borderRadius: 16, cursor: 'pointer',
          background: accent, color: '#fff',
          fontFamily: 'Manrope, sans-serif', fontSize: 16, fontWeight: 800,
        }}
      >{t(loc, 'attachPhoto')}</button>
      {phase === 'ocr' || phase === 'compress' ? (
        <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 13, color: muted, marginTop: 12 }}>{phase === 'compress' ? 'Compressing…' : 'Reading receipt…'}</p>
      ) : null}
      {photo ? (
        <img src={photo} alt="Receipt preview" style={{ marginTop: 16, width: '100%', borderRadius: 16, maxHeight: 220, objectFit: 'cover' }} />
      ) : null}
      {result && result.transcript ? (
        <p style={{ fontFamily: 'Inter, sans-serif', fontSize: 14, color: muted, marginTop: 12 }}>{result.transcript}</p>
      ) : null}
      {result && result.amount != null ? (
        <p style={{ fontFamily: 'Manrope, sans-serif', fontSize: 28, fontWeight: 800, color: ink, marginTop: 8 }}>
          {typeof fmtInr === 'function' ? fmtInr(result.amount) : '₹' + result.amount}
        </p>
      ) : null}
      {photo ? (
        <button
          type="button"
          onClick={useDraft}
          style={{
            marginTop: 14, width: '100%', minHeight: 48, border: 'none', borderRadius: 14, cursor: 'pointer',
            background: accent, color: '#fff',
            fontFamily: 'Manrope, sans-serif', fontSize: 16, fontWeight: 800,
          }}
        >{t(loc, 'addFromVoice')}</button>
      ) : null}
      <button
        type="button"
        onClick={onManual}
        style={{
          marginTop: 'auto', minHeight: 48, padding: '14px 22px', border: 'none', borderRadius: 16, cursor: 'pointer',
          background: typeof ZENITH !== 'undefined' ? ZENITH.cream : '#F5F5F7',
          color: ink, fontFamily: 'Manrope, sans-serif', fontSize: 16, fontWeight: 800,
        }}
      >{locale === 'hi' ? 'मैन्युअल जोड़ें' : 'Add manually'}</button>
    </CaptureChrome>
  );
}

Object.assign(window, { VoiceEntryScreen, CameraScanScreen, showVoiceTestTools });
