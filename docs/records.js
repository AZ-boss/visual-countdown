'use strict';
// Local-only task ledger. Backup imports are validated before any data is changed.
class CountdownRecords {
  static empty() { return {version:1,tasks:[],sessions:[],selected:null}; }
  static validate(data) {
    if(!data || data.version!==1 || !Array.isArray(data.tasks) || !Array.isArray(data.sessions) || data.tasks.length>10000 || data.sessions.length>100000) throw Error('备份格式不正确');
    const id=v=>typeof v==='string' && /^[a-zA-Z0-9_-]{1,100}$/.test(v);
    const name=v=>typeof v==='string' && v.trim().length>0 && v.length<=80;
    const tasks=data.tasks.map(t=>{if(!t || !id(t.id)||!name(t.name))throw Error('任务资料不正确');return {id:t.id,name:t.name.trim()};});
    const sessions=data.sessions.map(s=>{if(!s || !id(s.id)||!(s.taskId===null||id(s.taskId))||!(s.taskName===null||name(s.taskName))||!Number.isInteger(s.seconds)||s.seconds<1||s.seconds>3600||!Number.isSafeInteger(s.completedAt)||s.completedAt<0||s.completedAt>8640000000000000)throw Error('计时记录不正确');return {id:s.id,taskId:s.taskId,taskName:s.taskName,seconds:s.seconds,completedAt:s.completedAt};});
    if(new Set(tasks.map(t=>t.id)).size!==tasks.length||new Set(sessions.map(s=>s.id)).size!==sessions.length)throw Error('备份包含重复编号');
    return {version:1,tasks,sessions,selected:tasks.some(t=>t.id===data.selected)?data.selected:null};
  }
  constructor(data) { this.data=CountdownRecords.validate(data||CountdownRecords.empty()); }
  add(id,name) { const task={id,name:name.trim()};const next=CountdownRecords.validate({...this.data,tasks:[...this.data.tasks,task],selected:id});this.data=next;return task; }
  rename(id,name) { this.data=CountdownRecords.validate({...this.data,tasks:this.data.tasks.map(t=>t.id===id?{...t,name:name.trim()}:t)}); }
  remove(id) { this.data.tasks=this.data.tasks.filter(t=>t.id!==id);if(this.data.selected===id)this.data.selected=null; }
  complete(run,completedAt) { if(!run || this.data.sessions.some(s=>s.id===run.id))return false;const next=CountdownRecords.validate({...this.data,sessions:[...this.data.sessions,{id:run.id,taskId:run.taskId,taskName:run.taskName,seconds:run.seconds,completedAt}]});this.data=next;return true; }
  progress(run,remaining,at) {
    if(!run)return false;
    const seconds=Math.min(run.seconds,Math.max(0,Math.floor(run.seconds-remaining+0.000001)));
    if(seconds<1)return false;
    const existing=this.data.sessions.find(s=>s.id===run.id);
    if(existing && existing.taskId!==run.taskId)throw Error('计时任务编号冲突');
    if(existing && existing.seconds>=seconds)return false;
    const session={id:run.id,taskId:run.taskId,taskName:run.taskName,seconds,completedAt:Math.round(at)};
    this.data=CountdownRecords.validate({...this.data,sessions:[...this.data.sessions.filter(s=>s.id!==run.id),session]});return true;
  }
  merge(data) { const incoming=CountdownRecords.validate(data);const tasks=new Map(incoming.tasks.map(t=>[t.id,t]));this.data.tasks.forEach(t=>tasks.set(t.id,t));const sessions=new Map(incoming.sessions.map(s=>[s.id,s]));this.data.sessions.forEach(s=>{const other=sessions.get(s.id);if(other&&other.taskId!==s.taskId)throw Error('备份与本机有冲突的记录，未导入');sessions.set(s.id,other&&other.seconds>s.seconds?other:s);});this.data=CountdownRecords.validate({...this.data,tasks:[...tasks.values()],sessions:[...sessions.values()]}); }
  summary() { const groups=new Map();this.data.tasks.forEach(t=>groups.set(t.id,{...t,seconds:0,count:0,deleted:false}));for(const s of this.data.sessions){const key=s.taskId||'unassigned';if(!groups.has(key))groups.set(key,{id:key,name:s.taskName||'未命名',seconds:0,count:0,deleted:s.taskId!==null});const g=groups.get(key);g.seconds+=s.seconds;g.count++;}return [...groups.values()].sort((a,b)=>b.seconds-a.seconds); }
}
if(typeof module!=='undefined'&&module.exports)module.exports=CountdownRecords;else globalThis.CountdownRecords=CountdownRecords;
