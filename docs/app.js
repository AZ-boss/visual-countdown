'use strict';
(() => {
  const KEY = 'visual-countdown.web.v1';
  const CACHE_NAME = 'visual-countdown-web-v5';
  const $ = id => document.getElementById(id);
  const defaults = {minutes:25,remaining:1500,deadline:null,phase:'ready',background:'#ffffff',sector:'#ff3038',alarmPending:false};
  let saved = {};
  try { saved = JSON.parse(localStorage.getItem(KEY) || '{}') || {}; } catch {}
  const validColor = value => /^#[0-9a-f]{6}$/i.test(value || '');
  const minutes = Number.isInteger(saved.minutes) && saved.minutes >= 1 && saved.minutes <= 60 ? saved.minutes : 25;
  let state = {...defaults, minutes, remaining:minutes*60,
    background:validColor(saved.background) ? saved.background : defaults.background,
    sector:validColor(saved.sector) ? saved.sector : defaults.sector};
  if (['ready','running','paused','finished'].includes(saved.phase) && Number.isFinite(saved.remaining) && saved.remaining >= 0 && saved.remaining <= 3600) {
    state.phase = saved.phase; state.remaining = saved.remaining;
    state.deadline = Number.isFinite(saved.deadline) ? saved.deadline : null;
    if (state.phase === 'running' && !state.deadline) { state.phase = 'ready'; state.remaining = minutes * 60; }
  }
  state.alarmPending = saved.alarmPending === true && state.phase === 'finished';
  const RECORDS_KEY='visual-countdown.records.v1';
  let ledger, storageOK=true;
  try {ledger=new CountdownRecords(JSON.parse(localStorage.getItem(RECORDS_KEY)||'null'));}catch {ledger=new CountdownRecords();storageOK=false;}
  const newId=()=>crypto.randomUUID();
  let activeRun=null;
  try {if(saved.activeRun){CountdownRecords.validate({version:1,tasks:[],sessions:[{...saved.activeRun,completedAt:0}]});activeRun=saved.activeRun;}}catch{}
  // Old timers started before task records were introduced remain unassigned.
  if(!activeRun && ['running','paused'].includes(state.phase))activeRun={id:newId(),taskId:null,taskName:null,seconds:state.minutes*60};
  const persistRecords=()=>{try{localStorage.setItem(RECORDS_KEY,JSON.stringify(ledger.data));storageOK=true;return true;}catch{storageOK=false;$('records-status').textContent='浏览器无法保存记录，请立即备份；不要关闭页面。';return false;}};
  const duration=seconds=>{const n=Math.max(0,Math.floor(seconds)),h=Math.floor(n/3600),m=Math.floor(n%3600/60),r=n%60;return [h?`${h} 小时`:'',m?`${m} 分钟`:'',r?`${r} 秒`:''].filter(Boolean).join(' ')||'0 秒';};
  let recordsView=null;
  function renderRecords(){
    const view=[ledger.data.tasks,ledger.data.sessions,ledger.data.selected,state.phase,activeRun?.taskId,activeRun?.taskName];
    if(recordsView&&view.every((v,i)=>v===recordsView[i]))return;recordsView=view;
    const locked=state.phase==='running'||state.phase==='paused';
    const selected=locked?activeRun?.taskId:ledger.data.selected;
    const task=ledger.data.tasks.find(t=>t.id===selected);
    $('choose-task').textContent=`${task?.name||(locked?activeRun?.taskName:null)||'未命名'} · ${locked?'当前任务':'选择任务'}⌄`;
    const summary=ledger.summary();$('total-time').textContent=duration(summary.reduce((n,g)=>n+g.seconds,0));
    $('task-totals').replaceChildren();
    for(const g of summary){const row=document.createElement('div');row.className='total-row';const label=document.createElement('span');label.textContent=g.name+(g.deleted?'（已删除）':'');const value=document.createElement('span');value.textContent=`${duration(g.seconds)} · ${g.count} 次计时`;row.append(label,value);$('task-totals').append(row);}
    if(!summary.length){const p=document.createElement('p');p.className='records-hint';p.textContent='完成第一轮后，这里会记下你的投入。';$('task-totals').append(p);}
    $('task-options').replaceChildren();
    const option=(id,name)=>{const row=document.createElement('div');row.className='task-option';const pick=document.createElement('button');pick.className='task-pick';pick.textContent=(selected===id?'✓ ':'')+name;pick.disabled=locked;pick.onclick=()=>{ledger.data.selected=id;persistRecords();renderRecords();$('tasks-dialog').close();};row.append(pick);if(id){for(const [label,action] of [['改名',()=>{editingTask=id;$('rename-name').value=name;$('rename-dialog').showModal();}],['删除',()=>{editingTask=id;$('delete-dialog').showModal();}]]){const button=document.createElement('button');button.className='quiet';button.textContent=label;button.setAttribute('aria-label',`${label}任务 ${name}`);button.onclick=action;row.append(button);}}$('task-options').append(row);};
    option(null,'未命名');ledger.data.tasks.forEach(t=>option(t.id,t.name));
    $('task-form').hidden=locked;
    $('task-lock-hint').textContent=locked?'本轮任务已固定，改名会同步记录；开始下一轮前可重新选择。':'选择已有任务，也可以添加自己的任务。';
  }
  let editingTask=null;
  $('choose-task').onclick=()=>{renderRecords();$('tasks-dialog').showModal();};
  $('task-form').onsubmit=e=>{e.preventDefault();try{ledger.add(newId(),$('task-name').value);$('task-name').value='';$('task-error').textContent='';persistRecords();renderRecords();$('tasks-dialog').close();}catch{$('task-error').textContent='请输入 1–80 个字的任务名称。';}};
  $('rename-form').onsubmit=e=>{e.preventDefault();if(!$('rename-name').value.trim())return;ledger.rename(editingTask,$('rename-name').value);if(activeRun?.taskId===editingTask)activeRun.taskName=$('rename-name').value.trim();persistRecords();save();renderRecords();$('rename-dialog').close();};
  $('confirm-delete-task').onclick=()=>{ledger.remove(editingTask);persistRecords();renderRecords();$('delete-dialog').close();};
  $('backup-records').onclick=()=>{const data=JSON.stringify({app:'visual-countdown',exportedAt:new Date().toISOString(),...ledger.data},null,2);const url=URL.createObjectURL(new Blob([data],{type:'application/json'}));const a=document.createElement('a');a.href=url;a.download=`可视倒计时记录-${new Date().toISOString().slice(0,10)}.json`;a.click();setTimeout(()=>URL.revokeObjectURL(url),60000);$('records-status').textContent='已生成备份，请确认文件已保存到“文件”或下载文件夹。';};
  $('restore-records').onclick=()=>$('backup-file').click();
  $('backup-file').onchange=async e=>{const file=e.target.files[0];if(!file)return;try{if(file.size>20*1024*1024)throw Error('备份文件过大');const incoming=JSON.parse(await file.text());ledger.merge(incoming);persistRecords();renderRecords();$('records-status').textContent=storageOK?'已合并恢复，重复记录不会重复累计。':'已恢复到页面，但浏览器无法保存，请立即备份。';}catch(error){$('records-status').textContent=`未恢复：${error.message}。原有记录没有改变。`;}finally{e.target.value='';}};
  if(!storageOK)$('records-status').textContent='本机记录无法读取，原存储未覆盖。请先保留原备份或导出当前记录。';
  let focus = state.phase === 'running', wakeLock = null, wakeGeneration = 0, dragging = false;
  const ticks=[], labels=[], ns='http://www.w3.org/2000/svg';
  const point = (minute,r) => { const a=minute*Math.PI/30-Math.PI/2; return [300+Math.cos(a)*r,300+Math.sin(a)*r]; };
  for(let minute=0; minute<60; minute++) {
    const major=minute%5===0, [x1,y1]=point(minute,major?252:269),[x2,y2]=point(minute,284);
    const line=document.createElementNS(ns,'line');
    Object.entries({x1,y1,x2,y2,'stroke-width':major?4:2}).forEach(([k,v])=>line.setAttribute(k,v));
    $('ticks').append(line);ticks.push(line);
    if(major) {const [x,y]=point(minute,217),text=document.createElementNS(ns,'text');text.setAttribute('x',x);text.setAttribute('y',y);text.textContent=minute;$('labels').append(text);labels.push([minute,text]);}
  }
  const save=()=>{try{localStorage.setItem(KEY,JSON.stringify({...state,activeRun}));}catch{}};
  const alarm = new CountdownAlarm({onStatus:ready=>{
    $('alarm-sound-hint').hidden = ready;
    $('enable-alarm-sound').hidden = ready;
  }});
  function stopAlarm() {
    alarm.stop(); state.alarmPending = false;
    if ($('alarm-dialog').open) $('alarm-dialog').close();
    save(); keepAwake(false);
  }
  const editable=()=>state.phase==='ready'||state.phase==='finished';
  const dark=color=>{const n=parseInt(color.slice(1),16);return (.2126*(n>>16)+.7152*((n>>8)&255)+.0722*(n&255))/255 < .5;};
  const format=seconds=>{const n=Math.max(0,Math.ceil(seconds));return `${String(Math.floor(n/60)).padStart(2,'0')}:${String(n%60).padStart(2,'0')}`;};
  function render() {
    const fraction=Math.min(1,Math.max(0,state.remaining/3600));
    $('dial-bg').setAttribute('fill',state.background);$('sector').setAttribute('fill',state.sector);
    let d='';
    if(fraction>=1) d='M300 14 A286 286 0 1 1 300 586 A286 286 0 1 1 300 14 Z';
    else if(fraction>0) {const a=fraction*2*Math.PI-Math.PI/2,x=300+286*Math.cos(a),y=300+286*Math.sin(a);d=`M300 300 L300 14 A286 286 0 ${fraction>.5?1:0} 1 ${x} ${y} Z`;}
    $('sector').setAttribute('d',d);
    const ink=minute=> (dark(minute!==0&&minute<fraction*60?state.sector:state.background)?'#ffffff':'#161618');
    ticks.forEach((tick,minute)=>tick.setAttribute('stroke',ink(minute)));
    labels.forEach(([minute,label])=>label.setAttribute('fill',ink(minute)));
    $('ring').setAttribute('stroke',dark(state.background)?'#fff':'#161618');
    $('time').textContent=format(state.remaining);$('time').disabled=!editable();
    $('toggle').textContent=state.phase==='running'?'暂停':state.phase==='paused'?'继续':'开始';
    $('finished').hidden=state.phase!=='finished';
    if(state.alarmPending && !$('alarm-dialog').open) $('alarm-dialog').showModal();
    $('focus-again').hidden=state.phase!=='running';
    renderRecords();
    document.body.classList.toggle('focus-mode',focus);
    $('dial').setAttribute('aria-label',focus?`剩余 ${format(state.remaining)}，点按显示控制`:`时间表盘，当前 ${state.minutes} 分钟`);
    document.title=state.phase==='running'?`${format(state.remaining)} · 可视倒计时`:'可视倒计时 · Visual Countdown';
    $('background-color').value=state.background;$('sector-color').value=state.sector;
    document.querySelectorAll('.swatch').forEach(el=>el.classList.toggle('selected',state[el.dataset.kind]===el.dataset.color));
  }
  async function keepAwake(on) {
    const generation = ++wakeGeneration;
    if(!on){const previous=wakeLock;wakeLock=null;if(previous){try{await previous.release();}catch{}}return;}
    if(document.visibilityState!=='visible'||!('wakeLock' in navigator)||wakeLock)return;
    try {
      const lock=await navigator.wakeLock.request('screen');
      if(generation!==wakeGeneration||document.visibilityState!=='visible'||(state.phase!=='running'&&!state.alarmPending)){await lock.release();return;}
      wakeLock=lock;lock.addEventListener('release',()=>{if(wakeLock===lock)wakeLock=null;});
    }catch{}
  }
  function tick() {
    if(state.phase!=='running')return;
    state.remaining=Math.max(0,(state.deadline-Date.now())/1000);
    if(activeRun && ledger.progress(activeRun,state.remaining,Math.min(Date.now(),state.deadline)))persistRecords();
    if(state.remaining===0){activeRun=null;state.phase='finished';state.deadline=null;state.alarmPending=true;focus=false;save();keepAwake(true);alarm.start();}
    render();
  }
  function toggle() {
    if(state.phase==='running'){tick();if(state.phase==='running'){state.phase='paused';state.deadline=null;}focus=false;keepAwake(false);}
    else {if(!activeRun){const t=ledger.data.tasks.find(t=>t.id===ledger.data.selected);activeRun={id:newId(),taskId:t?.id||null,taskName:t?.name||null,seconds:state.minutes*60};}stopAlarm();void alarm.unlock();if(state.phase==='finished')state.remaining=state.minutes*60;state.phase='running';state.deadline=Date.now()+state.remaining*1000;focus=true;keepAwake(true);}
    save();render();
  }
  function reset(){if(state.phase==='running')tick();if(activeRun && ledger.progress(activeRun,state.remaining,Date.now()))persistRecords();activeRun=null;stopAlarm();state.phase='ready';state.remaining=state.minutes*60;state.deadline=null;focus=false;keepAwake(false);save();render();}
  function select(value){if(!editable())return;state.minutes=Math.max(1,Math.min(60,Math.round(value)));reset();}
  function selectAt(event){const rect=$('dial').getBoundingClientRect(),x=event.clientX-rect.left-rect.width/2,y=event.clientY-rect.top-rect.height/2;if(Math.hypot(x,y)<12)return;const a=(Math.atan2(x,-y)+2*Math.PI)%(2*Math.PI);select(Math.round(a*30/Math.PI)||60);}
  $('dial').addEventListener('pointerdown',e=>{if(!editable()||focus)return;dragging=true;$('dial').setPointerCapture(e.pointerId);selectAt(e);e.preventDefault();});
  $('dial').addEventListener('pointermove',e=>{if(dragging)selectAt(e);});
  $('dial').addEventListener('pointerup',()=>{dragging=false;});
  $('dial').addEventListener('pointercancel',()=>{dragging=false;});
  $('dial').addEventListener('click',()=>{if(state.phase==='running'){focus=!focus;render();}});
  $('dial').addEventListener('keydown',e=>{if(['Enter',' '].includes(e.key)){e.preventDefault();if(state.phase==='running'){focus=!focus;render();}else{$('time').click();}}else if(editable()&&['ArrowUp','ArrowRight','ArrowDown','ArrowLeft'].includes(e.key)){e.preventDefault();select(state.minutes+(['ArrowUp','ArrowRight'].includes(e.key)?1:-1));}});
  $('preview-sound').addEventListener('click',()=>{void alarm.preview();});
  $('stop-alarm').addEventListener('click',()=>{stopAlarm();render();});
  $('enable-alarm-sound').addEventListener('click',async()=>{
    if(await alarm.unlock() && state.alarmPending) void alarm.playRound();
  });
  $('alarm-dialog').addEventListener('cancel',event=>{event.preventDefault();stopAlarm();render();});
  $('toggle').addEventListener('click',toggle);$('reset').addEventListener('click',reset);
  $('focus-again').addEventListener('click',()=>{focus=true;render();});
  $('time').addEventListener('click',()=>{if(!editable())return;$('minutes').value=state.minutes;$('input-error').hidden=true;$('duration-dialog').showModal();});
  $('duration-form').addEventListener('submit',e=>{e.preventDefault();const n=Number($('minutes').value);if(!Number.isInteger(n)||n<1||n>60){$('input-error').hidden=false;return;}select(n);$('duration-dialog').close();});
  $('open-colors').addEventListener('click',()=>$('colors-dialog').showModal());
  $('help-button').addEventListener('click',()=>$('help-dialog').showModal());
  document.querySelectorAll('[data-close]').forEach(el=>el.addEventListener('click',()=>$(el.dataset.close).close()));
  const changeColor=(kind,color)=>{if(!validColor(color))return;state[kind]=color.toLowerCase();save();render();};
  $('background-color').addEventListener('input',e=>changeColor('background',e.target.value));
  $('sector-color').addEventListener('input',e=>changeColor('sector',e.target.value));
  const presets={background:[['白色','#ffffff'],['米色','#f3e9d2'],['浅蓝','#dbeafe'],['深灰','#242424']],sector:[['红色','#ff3038'],['蓝色','#2563eb'],['绿色','#168a54'],['橙色','#f59e0b'],['紫色','#8b5cf6']]};
  Object.entries(presets).forEach(([kind,colors])=>colors.forEach(([name,color])=>{const el=document.createElement('button');el.type='button';el.className='swatch';el.dataset.kind=kind;el.dataset.color=color;el.style.setProperty('--swatch',color);el.setAttribute('aria-label',`${kind==='background'?'背景':'扇面'}${name}`);el.title=el.getAttribute('aria-label');el.addEventListener('click',()=>changeColor(kind,color));$(`${kind}-presets`).append(el);}));
  $('default-colors').addEventListener('click',()=>{state.background=defaults.background;state.sector=defaults.sector;save();render();});
  document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible'){const pending=state.alarmPending;tick();if(pending)void alarm.playRound();if(state.phase==='running'||state.alarmPending)keepAwake(true);}else save();});
  window.addEventListener('pagehide',save);
  async function offlineStatus(){try{const paths=['./','./index.html','./styles.css?v=5','./app.js?v=5','./alarm.js?v=5','./records.js?v=5','./manifest.webmanifest','./icons/icon-192.png','./icons/icon-512.png','./icons/apple-touch-icon.png'];const ready=await caches.has(CACHE_NAME)&&(await Promise.all(paths.map(path=>caches.match(new URL(path,location.href))))).every(Boolean);$('offline-status').textContent=ready?'离线已就绪':navigator.onLine?'正在准备离线使用…':'首次使用请先联网';}catch{$('offline-status').textContent='当前浏览器无法启用离线缓存';}}
  if('serviceWorker' in navigator && window.isSecureContext){
    navigator.serviceWorker.addEventListener('message',event=>{if(event.data?.type==='OFFLINE_READY')offlineStatus();});
    navigator.serviceWorker.register('./sw.js',{updateViaCache:'none'}).then(reg=>{navigator.serviceWorker.ready.then(()=>offlineStatus());if(reg.installing)reg.installing.addEventListener('statechange',offlineStatus);offlineStatus();}).catch(()=>{$('offline-status').textContent='离线准备失败，请联网后重新打开';});
  }else{$('offline-status').textContent='请通过 Safari 的网页地址打开以启用离线';}
  window.addEventListener('online',offlineStatus);window.addEventListener('offline',offlineStatus);
  if(state.alarmPending) alarm.start();
  tick();render();setInterval(tick,200);
  if(state.phase==='running'||state.alarmPending)keepAwake(true);
})();
