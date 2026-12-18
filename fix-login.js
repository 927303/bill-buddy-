/* Bill Buddy login hardening v4.
   Keeps email/signup/magiclink compatibility, avoids false expired-OTP errors
   when the matching account already has a valid session, and gives a clear
   resend path for genuinely expired codes. */
(function () {
  'use strict';
  if (window.__bbLoginV4) return;
  window.__bbLoginV4 = true;
  var KEY = 'bb_otp_state';

  function ready() {
    try {
      return typeof sb === 'object' && typeof verify === 'function' &&
        typeof loginView === 'function' && typeof sendOtp === 'function' &&
        typeof norm === 'function' && typeof tick === 'function';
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
  function clearState() {
    try { sessionStorage.removeItem(KEY); } catch (e) {}
  }
  function saveState() {
    try {
      sessionStorage.setItem(KEY, JSON.stringify({
        e: otpEmail, until: Date.now() + 60000, t: Date.now()
      }));
    } catch (e) {}
  }
  function isExpired(err) {
    var s = ((err && (err.code || err.message)) || '').toString().toLowerCase();
    return s.indexOf('otp_expired') >= 0 ||
      s.indexOf('token has expired') >= 0 ||
      s.indexOf('token is expired') >= 0;
  }

  function install() {
    window.sendOtp = async function (rs) {
      if (window.__bbSending) return;
      var btn;
      if (!rs) {
        var em = $('#em');
        if (!em) return;
        var e = em.value.trim();
        if (!/^[^@\\s]+@(gmail|googlemail)\\.com$/i.test(e))
          return toast('Please enter a valid Gmail address');
        otpEmail = norm(e);
        window._nm = ($('#nm') && $('#nm').value.trim()) || '';
        try {
          localStorage.setItem('bb_keep', $('#kp') && $('#kp').checked ? '1' : '0');
        } catch (x) {}
      }
      if (rs && cd > 0) return;
      btn = $('#sbtn') || $('#rs');
      window.__bbSending = 1;
      if (btn) btn.disabled = true;
      try {
        var r = await sb.auth.signInWithOtp({
          email: otpEmail,
          options: {
            shouldCreateUser: true,
            data: { name: window._nm || otpEmail.split('@')[0] }
          }
        });
        if (r.error) {
          if (btn) btn.disabled = false;
          return toast('Could not send code: ' + info(r.error));
        }
        cd = 60;
        saveState();
        if (!rs) loginView('otp');
        else { toast('New code sent'); tick(); }
      } catch (x) {
        if (btn) btn.disabled = false;
        toast('Could not send code: ' + info(x));
      } finally {
        window.__bbSending = 0;
      }
    };

    window.verify = async function () {
      if (window.__bbVerifying) return;
      if (Date.now() < lockUntil)
        return toast('Too many wrong tries. Try again in a few minutes.');
      var o = $('#otp');
      if (!o) return;
      var tk = (o.value || '').replace(/\\D/g, '');
      if (tk.length !== 6) return toast('Enter the 6-digit code');

      window.__bbVerifying = 1;
      var vb = $('#vbtn');
      if (vb) vb.disabled = true;
      var ok = false, last = null;
      try {
        var types = ['email', 'signup', 'magiclink'];
        for (var i = 0; i < types.length && !ok; i++) {
          var r = await sb.auth.verifyOtp({
            email: otpEmail, token: tk, type: types[i]
          });
          if (!r.error) ok = true;
          else last = r.error;
        }

        /* If another valid auth flow already established this same account,
           do not show a misleading expired-code toast over the working app. */
        if (!ok) {
          var current = await sb.auth.getSession();
          var session = current && current.data && current.data.session;
          var sessionEmail = session && session.user && session.user.email;
          if (session && sessionEmail && norm(sessionEmail) === norm(otpEmail)) {
            ok = true;
          }
        }
      } catch (x) {
        last = x;
      } finally {
        window.__bbVerifying = 0;
        if (vb) vb.disabled = false;
      }

      if (!ok) {
        if (++fails >= 5) {
          lockUntil = Date.now() + 300000;
          fails = 0;
          return toast('Locked for 5 minutes');
        }
        o.value = '';
        if (isExpired(last)) {
          cd = 0;
          var resend = $('#rs');
          if (resend) { resend.disabled = false; resend.textContent = 'Resend OTP'; }
          return toast('OTP expire ho gaya. Resend OTP karke naya code daalein.');
        }
        return toast('Code problem: ' + info(last));
      }

      fails = 0;
      clearState();
      await boot();
    };

    var vbtn = $('#vbtn');
    if (vbtn) vbtn.onclick = window.verify;

    var tries = 0;
    var iv = setInterval(function () {
      tries++;
      if (document.getElementById('otp')) {
        clearInterval(iv);
        return;
      }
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

  var n = 0;
  var w = setInterval(function () {
    n++;
    if (ready()) {
      clearInterval(w);
      try { install(); } catch (e) {}
    } else if (n > 400) clearInterval(w);
  }, 50);
})();
