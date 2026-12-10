(function () {
  var installed = false;
  var pending = null;

  function apply() {
    if (installed) return true;

    if (
      typeof verify !== 'function' ||
      typeof sb === 'undefined' ||
      typeof boot !== 'function'
    ) return false;

    installed = true;

    window.verify = function () {
      if (pending) return pending;

      if (Date.now() < lockUntil) {
        return Promise.resolve(
          toast('Too many wrong tries. Try again in a few minutes.')
        );
      }

      var el = document.getElementById('otp');
      if (!el) return Promise.resolve();

      var token = el.value;
      if (token.length !== 6) {
        return Promise.resolve(toast('Enter the 6-digit code'));
      }

      var button = document.getElementById('vbtn');
      if (button) button.disabled = true;

      var request = (async function () {
        try {
          var result = await sb.auth.verifyOtp({
            email: otpEmail,
            token: token,
            type: 'email'
          });

          if (result.error) {
            if (++fails >= 5) {
              lockUntil = Date.now() + 300000;
              fails = 0;
              toast('Locked for 5 minutes');
              return;
            }

            var input = document.getElementById('otp');
            if (input) input.value = '';
            toast('Wrong or expired code');
            return;
          }

          fails = 0;
          await boot();

        } catch (e) {
          toast('Could not verify code. Please try again.');
        }
      })();

      pending = request.finally(function () {
        pending = null;
        var currentButton = document.getElementById('vbtn');
        if (currentButton) currentButton.disabled = false;
      });

      return pending;
    };

    var originalSignOut = sb.auth.signOut.bind(sb.auth);
    sb.auth.signOut = function () {
      return originalSignOut({ scope: 'local' });
    };

    return true;
  }

  if (!apply()) {
    var n = 0;
    var iv = setInterval(function () {
      if (apply() || ++n > 200) clearInterval(iv);
    }, 50);
  }
})();
