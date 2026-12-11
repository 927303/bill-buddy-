/* Bill Buddy login fix: stops the same OTP code from being verified twice.
   Safe add-on. It does not change index.html. If anything goes wrong it does nothing. */
(function () {
  try {
    if (!window.fetch || window.__bbVerifyGuard) return;
    window.__bbVerifyGuard = true;
    var realFetch = window.fetch;
    var seen = {};
    window.fetch = function (input, init) {
      try {
        var url = typeof input === 'string' ? input : (input && input.url) || '';
        var method = String((init && init.method) || (input && input.method) || 'GET').toUpperCase();
        if (method === 'POST' && url.indexOf('/auth/v1/verify') > -1 && init && typeof init.body === 'string') {
          var key = init.body;
          var now = Date.now();
          var old = seen[key];
          if (old && now - old.t < 20000) {
            return old.p.then(function (r) { return r.clone(); });
          }
          var p = realFetch.call(this, input, init);
          var entry = { t: now, p: p };
          seen[key] = entry;
          p.then(function (r) { if (!r.ok && seen[key] === entry) delete seen[key]; },
                 function () { if (seen[key] === entry) delete seen[key]; });
          return p.then(function (r) { return r.clone(); });
        }
      } catch (e) { /* fall through to normal fetch */ }
      return realFetch.apply(this, arguments);
    };
  } catch (e) { /* never break the app */ }
})();
