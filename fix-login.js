/* Bill Buddy login fix v1: stops double OTP verify and makes logout local */
(function(){
  var busy=false,done=false;
  function apply(){
    if(done)return true;
    if(typeof verify!=='function'||typeof loginView!=='function'||typeof sb==='undefined'||typeof boot!=='function')return false;
    done=true;
    var oldLogin=window.loginView;
    window.loginView=function(){busy=false;return oldLogin.apply(this,arguments)};
    window.verify=async function(){
      if(busy)return;
      if(Date.now()<lockUntil)return toast('Too many wrong tries. Try again in a few minutes.');
      var el=$('#otp');if(!el)return;
      var tk=el.value;if(tk.length!==6)return toast('Enter the 6-digit code');
      busy=true;var vb=$('#vbtn');if(vb)vb.disabled=true;
      setTimeout(function(){busy=false},20000);
      var res;
      try{res=await sb.auth.verifyOtp({email:otpEmail,token:tk,type:'email'})}catch(e){res={error:e}}
      if(res.error){
        busy=false;if(vb)vb.disabled=false;
        if(++fails>=5){lockUntil=Date.now()+3e5;fails=0;return toast('Locked for 5 minutes')}
        var el2=$('#otp');if(el2)el2.value='';
        return toast('Wrong or expired code');
      }
      boot();
    };
    var so=sb.auth.signOut.bind(sb.auth);
    sb.auth.signOut=function(o){return so(o||{scope:'local'})};
    return true;
  }
  if(!apply()){var n=0,iv=setInterval(function(){if(apply()||++n>200)clearInterval(iv)},50)}
})();
