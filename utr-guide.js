/* Bill Buddy – payment guide add-on. If this file has any problem, only this guide stops; the site keeps working. */
(function(){try{
var T={
en:{lbl:'Transaction ID (UTR) – shown in your UPI app after paying',
 head:'📌 Read this before you pay',
 what:'<b>What is UTR?</b> It is the 12-digit transaction number of your payment.',
 steps:['Pay using any UPI app (PhonePe, GPay, Paytm).','Open that app and tap the payment you just made.','Find <b>UTR</b> or <b>UPI Ref No / Transaction ID</b>.','Copy it and paste it in the box below.'],
 ex:'Example: 412345678901. Do not enter your phone number.',
 warnT:'⚠️ Premium does not start immediately',
 warn:'Sending the UTR does not activate your plan. Premium starts only after our Super Admin checks that the money has reached the bank account and activates it. This usually takes 5-10 hours.',
 rules:['Send the request only after you have actually paid.','Enter the correct UTR. A wrong or fake UTR will be rejected.','The same UTR cannot be used twice.'],
 chk:'I have paid, and I understand Premium starts only after Admin verification.',
 need:'Please tick the box to confirm before sending.',
 phone:'This looks like a phone number. Please enter the UTR / Transaction ID from your UPI app.'},
hi:{lbl:'ट्रांजैक्शन ID (UTR) – पेमेंट के बाद आपकी UPI ऐप में दिखता है',
 head:'📌 पेमेंट से पहले यह पढ़ें',
 what:'<b>UTR क्या है?</b> यह आपके पेमेंट का 12 अंकों का ट्रांजैक्शन नंबर है।',
 steps:['किसी भी UPI ऐप (PhonePe, GPay, Paytm) से पेमेंट करें।','उस ऐप में अभी किए गए पेमेंट पर टैप करें।','वहाँ <b>UTR</b> या <b>UPI Ref No / Transaction ID</b> मिलेगा।','उसे कॉपी करके नीचे वाले बॉक्स में डालें।'],
 ex:'उदाहरण: 412345678901। अपना फोन नंबर न डालें।',
 warnT:'⚠️ Premium तुरंत शुरू नहीं होता',
 warn:'UTR भेजने से प्लान चालू नहीं होता। Super Admin जब बैंक में पैसा आया हुआ जाँच कर लेगा और प्लान चालू करेगा, तभी Premium शुरू होगा। इसमें आमतौर पर 5-10 घंटे लगते हैं।',
 rules:['रिक्वेस्ट तभी भेजें जब पेमेंट सच में हो चुका हो।','सही UTR डालें। गलत या नकली UTR रिजेक्ट कर दिया जाएगा।','एक UTR दोबारा इस्तेमाल नहीं हो सकता।'],
 chk:'मैंने पेमेंट कर दिया है, और मैं समझता/समझती हूँ कि Premium Admin की जाँच के बाद ही शुरू होगा।',
 need:'भेजने से पहले बॉक्स पर टिक करें।',
 phone:'यह फोन नंबर जैसा लगता है। कृपया अपनी UPI ऐप वाला UTR / Transaction ID डालें।'},
hing:{lbl:'Transaction ID (UTR) – payment ke baad aapki UPI app mein dikhta hai',
 head:'📌 Payment se pehle yeh padho',
 what:'<b>UTR kya hai?</b> Yeh aapke payment ka 12 ank ka transaction number hai.',
 steps:['Kisi bhi UPI app (PhonePe, GPay, Paytm) se payment karo.','Us app mein abhi wale payment par tap karo.','Wahan <b>UTR</b> ya <b>UPI Ref No / Transaction ID</b> milega.','Use copy karke neeche wale box mein daalo.'],
 ex:'Example: 412345678901. Apna phone number mat daalna.',
 warnT:'⚠️ Premium turant shuru nahi hota',
 warn:'UTR bhejne se plan chalu nahi hota. Super Admin jab bank mein paisa aaya hua check karke plan activate karega, tabhi Premium shuru hoga. Isme aam taur par 5-10 ghante lagte hain.',
 rules:['Request tabhi bhejo jab payment sach mein ho chuka ho.','Sahi UTR daalo. Galat ya nakli UTR reject ho jayega.','Ek UTR dobara use nahi ho sakta.'],
 chk:'Maine payment kar diya hai, aur main samajhta/samajhti hoon ki Premium Admin verification ke baad hi shuru hoga.',
 need:'Bhejne se pehle box par tick karo.',
 phone:'Yeh phone number jaisa lagta hai. Apni UPI app wala UTR / Transaction ID daalo.'}};
function L(){var k=localStorage.getItem('bb_lang');return T[k]||T.en}
function add(){
 var u=document.getElementById('utr');if(!u||document.getElementById('utrguide'))return;
 var t=L(),lab=u.previousElementSibling;
 var g=document.createElement('div');g.id='utrguide';
 g.innerHTML='<div style="background:rgba(255,255,255,.14);border:1px solid #f5c15a;border-radius:16px;padding:12px 14px;margin-top:14px;font-size:14px;line-height:1.45">'
  +'<div style="font:700 17px Georgia,serif;color:#f5c15a;margin-bottom:6px">'+t.head+'</div>'
  +'<div>'+t.what+'</div><ol style="margin:8px 0;padding-left:20px">'+t.steps.map(function(s){return '<li style="margin:3px 0">'+s+'</li>'}).join('')+'</ol>'
  +'<div style="opacity:.85;font-size:13px">'+t.ex+'</div></div>'
  +'<div style="background:linear-gradient(135deg,#f5c15a,#ffe08a);color:#3a0a2a;border-radius:16px;padding:12px 14px;margin-top:12px;font-size:14px;line-height:1.45;box-shadow:0 4px 16px rgba(0,0,0,.3)">'
  +'<div style="font:700 17px Georgia,serif;margin-bottom:4px">'+t.warnT+'</div><div style="font-weight:600">'+t.warn+'</div>'
  +'<ul style="margin:8px 0 0;padding-left:20px">'+t.rules.map(function(s){return '<li style="margin:3px 0">'+s+'</li>'}).join('')+'</ul></div>';
 var anchor=(lab&&lab.tagName==='LABEL')?lab:u;
 anchor.parentNode.insertBefore(g,anchor);
 if(lab&&lab.tagName==='LABEL'){lab.textContent=t.lbl;lab.style.marginTop='14px'}
 // old small note: make it stand out
 var ps=document.querySelectorAll('.pay p');for(var i=0;i<ps.length;i++){if(/does not confirm payment/i.test(ps[i].textContent))ps[i].style.display='none'}
 var sub=document.getElementById('sub');
 if(sub&&!document.getElementById('utrchk')){
  var c=document.createElement('label');c.style.cssText='display:flex;gap:10px;align-items:flex-start;background:rgba(255,255,255,.14);border:1px solid #f5c15a;border-radius:14px;padding:10px 12px;margin:12px 0;font-size:14px;line-height:1.4;cursor:pointer';
  c.innerHTML='<input type="checkbox" id="utrchk" style="width:22px;height:22px;margin:0;flex:0 0 auto"><span>'+t.chk+'</span>';
  sub.parentNode.insertBefore(c,sub)}
}
new MutationObserver(add).observe(document.documentElement,{childList:true,subtree:true});
document.addEventListener('click',function(e){
 var b=e.target.closest&&e.target.closest('#sub');if(!b)return;var t=L();
 var v=((document.getElementById('utr')||{}).value||'').trim();
 if(/^[6-9]\d{9}$/.test(v)){e.stopImmediatePropagation();e.preventDefault();if(window.toast)toast(t.phone);return}
 var c=document.getElementById('utrchk');
 if(c&&!c.checked){e.stopImmediatePropagation();e.preventDefault();if(window.toast)toast(t.need)}
},true);
}catch(e){}})();
