/* Bill Buddy login fix v2: own verify handler, one request only, clear on-screen messages */
(function(){
 if(window.__bbfix2)return;window.__bbfix2=1;
 var busy=false,f2=0,lock2=0;
 function msg(t,ok){var m=document.getElementById('bbmsg'),o=document.getElementById('otp');
  if(!m&&o){m=document.createElement('div');m.id='bbmsg';m.style.cssText='margin:8px 0;font-size:14px;text-align:center';o.parentNode.insertBefore(m,o.nextSibling)}
  if(m){m.style.color=ok?'#1f6f4a':'#d64545';m.textContent=t}}
 function btn(t){var b=document.getElementById('vbtn');if(b)b.textContent=t}
 async function go(){
  if(busy)return;
  var o=document.getElementById('otp');if(!o)return;
  var tk=(o.value||'').replace(/\D/g,'');
  if(tk.length!==6)return msg('6 digit ka code daalein');
  if(Date.now()<lock2)return msg('Bahut galat try ho gaye. 5 minute baad dobara karein.');
  if(typeof otpEmail==='undefined'||!otpEmail)return msg('Email yaad nahi raha. Change email dabakar dobara code mangwayein.');
  busy=true;btn('Verifying...');msg('Code check ho raha hai...',true);
  var timer=setTimeout(function(){busy=false;btn('Verify');msg('Bahut der lag gayi. Internet check karke Verify dobara dabayein.')},25000);
  var res;
  try{res=await sb.auth.verifyOtp({email:otpEmail,token:tk,type:'email'})}catch(e){res={error:e}}
  clearTimeout(timer);
  if(res.error){
   busy=false;btn('Verify');
   if(++f2>=5){lock2=Date.now()+3e5;f2=0;return msg('5 galat try. 5 minute ruk jaiye.')}
   var o2=document.getElementById('otp');if(o2)o2.value='';
   return msg('Code nahi chala ('+String(res.error.message||'error')+'). Gmail ka sabse naya email kholein aur sirf uska code daalein.');
  }
  msg('Login ho gaya. App khul raha hai...',true);
  try{await boot()}catch(e){busy=false;btn('Verify');return msg('App start error: '+(e&&e.message||e))}
  setTimeout(function(){if(document.getElementById('otp')){busy=false;btn('Verify');msg('Login ho gaya par app nahi khula. Ctrl+F5 karke dekhein.')}},8000);
 }
 document.addEventListener('click',function(e){var b=e.target&&e.target.closest&&e.target.closest('#vbtn');if(b){e.stopPropagation();e.preventDefault();go()}},true);
 document.addEventListener('input',function(e){var t=e.target;if(t&&t.id==='otp'){e.stopPropagation();t.value=t.value.replace(/\D/g,'').slice(0,6);if(t.value.length===6)go()}},true);
 var n=0,iv=setInterval(function(){try{if(typeof sb!=='undefined'&&sb.auth){if(!sb.auth.__lf){sb.auth.__lf=1;var so=sb.auth.signOut.bind(sb.auth);sb.auth.signOut=function(o){return so(o||{scope:'local'})}}clearInterval(iv)}}catch(e){}if(++n>200)clearInterval(iv)},100);
})();
