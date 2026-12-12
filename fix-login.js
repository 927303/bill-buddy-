/* Bill Buddy login hardening v3 (replaces fix-login.js v1 and v2).
   Add-on only: does not edit index.html. If anything goes wrong it does nothing.
   1) One verify request at a time, one send request at a time.
   2) Real Supabase error code is shown (example: otp_expired 403), so the true cause is visible on the phone.
   3) OTP screen, email and resend timer survive a page reload (Gmail app switch on mobile).
   Preserved: 60s resend timer, 5-wrong-attempt lock, Gmail-only login, existing design. */
(function () {
  'use strict';
  if (window.__bbLoginV2) return;
  window.__bbLoginV2 = true;
  var KEY = 'bb_otp_state';

  function ready() {
    try {
      return typeof sb === 'object' && typeof verify === 'function' && typeof loginView === 'function' &&
        typeof sendOtp === 'function' && typeof norm === 'function' && typeof tick === 'function';
    } catch (e) { return false; }
  }
  function info(err) {
    if (!err) return 'unknown';
    var parts = [];
    if (err.code) parts.push(err.code);
    if (err.status) parts.push(err.status);
    parts.push(err.message || String(err));
    return parts.join(' | ');
  }
  function saveState() {
    try { sessionStorage.setItem(KEY, JSON.stringify({ e: otpEmail, until: Date.now() + 60000, t: Date.now() })); } catch (e) {}
  }
  function clearState() { try { sessionStorage.removeItem(KEY); } catch (e) {} }

  function install() {
    window.sendOtp = async function (rs) {
      if (window.__bbSending) return;
      var btn;
      if (!rs) {
        var em = $('#em'); if (!em) return;
        var e = em.value.trim();
        if (!/^[^@\s]+@(gmail|googlemail)\.com$/i.test(e)) return toast('Please enter a valid Gmail address');
        otpEmail = norm(e);
        window._nm = ($('#nm') && $('#nm').value.trim()) || '';
        try { localStorage.setItem('bb_keep', $('#kp') && $('#kp').checked ? '1' : '0'); } catch (x) {}
      }
      if (rs && cd > 0) return;
      btn = $('#sbtn') || $('#rs');
      window.__bbSending = 1;
      if (btn) btn.disabled = true;
      try {
        var r = await sb.auth.signInWithOtp({
          email: otpEmail,
          options: { shouldCreateUser: true, data: { name: window._nm || otpEmail.split('@')[0] } }
        });
        if (r.error) { if (btn) btn.disabled = false; return toast('Could not send code: ' + info(r.error)); }
        cd = 60; saveState();
        if (!rs) { loginView('otp'); } else { toast('New code sent'); tick(); }
      } catch (x) {
        if (btn) btn.disabled = false;
        toast('Could not send code: ' + info(x));
      } finally { window.__bbSending = 0; }
    };

    window.verify = async function () {
      if (window.__bbVerifying) return;
      if (Date.now() < lockUntil) return toast('Too many wrong tries. Try again in a few minutes.');
      var o = $('#otp'); if (!o) return;
      var tk = (o.value || '').replace(/\D/g, '');
      if (tk.length !== 6) return toast('Enter the 6-digit code');
      window.__bbVerifying = 1;
      var vb = $('#vbtn'); if (vb) vb.disabled = true;
      var ok = false, last = null, types = ['email', 'signup', 'magiclink'];
      try {
        for (var i = 0; i < types.length && !ok; i++) {
          var r = await sb.auth.verifyOtp({ email: otpEmail, token: tk, type: types[i] });
          if (!r.error) ok = true; else last = r.error;
        }
      } catch (x) { last = x; }
      window.__bbVerifying = 0;
      if (vb) vb.disabled = false;
      if (!ok) {
        if (++fails >= 5) { lockUntil = Date.now() + 3e5; fails = 0; return toast('Locked for 5 minutes'); }
        o.value = '';
        return toast('Code problem: ' + info(last));
      }
      clearState();
      boot();
    };

    var vbtn = $('#vbtn'); if (vbtn) vbtn.onclick = window.verify;

    /* restore OTP screen after reload */
    var tries = 0, iv = setInterval(function () {
      tries++;
      if (document.getElementById('otp')) { clearInterval(iv); return; }
      if (document.getElementById('login')) {
        clearInterval(iv);
        try {
          var s = JSON.parse(sessionStorage.getItem(KEY) || 'null');
          if (s && s.e && Date.now() - s.t < 300000) {
            otpEmail = s.e;
            cd = Math.max(0, Math.ceil((s.until - Date.now()) / 1000));
            loginView('otp');
          }
        } catch (e) {}
        return;
      }
      if (tries > 100) clearInterval(iv);
    }, 50);
  }

  var n = 0, w = setInterval(function () {
    n++;
    if (ready()) { clearInterval(w); try { install(); } catch (e) {} }
    else if (n > 400) clearInterval(w);
  }, 50);
})();
