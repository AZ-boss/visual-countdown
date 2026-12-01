'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const {CountdownAlarm} = require('../docs/alarm.js');
function fixture({visible = true, blocked = false, deferred = false} = {}) {
  const oscillators = [], repeaters = new Map();
  let serial = 0, resolveResume;
  const context = {
    state: 'suspended', currentTime: 10, destination: {},
    resume() {
      if(blocked) return Promise.reject(new Error('User gesture required'));
      if(deferred) return new Promise(resolve=>{resolveResume=()=>{this.state='running';resolve();};});
      this.state='running'; return Promise.resolve();
    },
    createOscillator() {
      const oscillator={frequency:{setValueAtTime(value){oscillator.hz=value;}},connect(){},disconnect(){this.disconnected=true;},start(at){this.startedAt=at;},stop(at){this.stops=(this.stops||[]).concat(at===undefined?'immediate':at);}};
      oscillators.push(oscillator); return oscillator;
    },
    createGain(){return {gain:{setValueAtTime(){},linearRampToValueAtTime(){}},connect(){},disconnect(){}};}
  };
  const f={oscillators,repeaters,context,status:[],visible};
  f.alarm = new CountdownAlarm({createContext:()=>context,isVisible:()=>f.visible,
    setRepeater:callback=>{const id=++serial;repeaters.set(id,callback);return id;},
    clearRepeater:id=>repeaters.delete(id),onStatus:ready=>f.status.push(ready)});
  f.resolveResume=()=>resolveResume(); return f;
}
const settle=()=>new Promise(resolve=>setImmediate(resolve));
test('preview plays one three-chime round without a repeating alarm',async()=>{
  const f=fixture(); await f.alarm.preview();
  assert.equal(f.oscillators.length,6); assert.deepEqual(f.oscillators.map(o=>o.hz),[880,1760,880,1760,880,1760]);
  assert.equal(f.repeaters.size,0); f.alarm.stop();
  assert.ok(f.oscillators.every(o=>o.stops.includes('immediate')&&o.disconnected));
});
test('alarm repeats and Stop cancels both queued tones and future rounds',async()=>{
  const f=fixture();await f.alarm.unlock();f.alarm.start();await settle();
  assert.equal(f.oscillators.length,6);assert.equal(f.repeaters.size,1);
  const callback=[...f.repeaters.values()][0];callback();await settle();assert.equal(f.oscillators.length,12);
  f.alarm.stop();assert.equal(f.repeaters.size,0);assert.ok(f.oscillators.every(o=>o.stops.includes('immediate')));
  callback();await settle();assert.equal(f.oscillators.length,12);
});
test('hidden pages do not queue sounds; returning to foreground can alert',async()=>{
  const f=fixture({visible:false});await f.alarm.unlock();f.alarm.start();await settle();
  assert.equal(f.oscillators.length,0);f.visible=true;await f.alarm.playRound();assert.equal(f.oscillators.length,6);f.alarm.stop();
});
test('a delayed audio resume cannot play after the user stops',async()=>{
  const f=fixture({deferred:true});f.alarm.context=f.context;
  f.alarm.start();f.alarm.stop();f.resolveResume();await settle();
  assert.equal(f.oscillators.length,0);assert.equal(f.repeaters.size,0);
});
test('blocked audio reports unavailable instead of crashing or pretending to ring',async()=>{
  const f=fixture({blocked:true});assert.equal(await f.alarm.unlock(),false);
  f.alarm.start();await settle();assert.equal(f.oscillators.length,0);assert.equal(f.status.at(-1),false);f.alarm.stop();
});
test('starting twice leaves only one repeating reminder',async()=>{
  const f=fixture();await f.alarm.unlock();f.alarm.start();await settle();f.alarm.start();await settle();
  assert.equal(f.repeaters.size,1);assert.ok(f.oscillators.slice(0,6).every(o=>o.stops.includes('immediate')));f.alarm.stop();
});
test('default browser timers are called on the global object, not the alarm instance',()=>{
  const f=fixture();f.context.state='running';
  const savedSet=globalThis.setInterval,savedClear=globalThis.clearInterval;
  let cleared=false;
  globalThis.setInterval=function(){assert.equal(this,globalThis);return 99;};
  globalThis.clearInterval=function(id){assert.equal(this,globalThis);assert.equal(id,99);cleared=true;};
  try {
    const alarm=new CountdownAlarm({createContext:()=>f.context,isVisible:()=>true});
    alarm.context=f.context;alarm.start();alarm.stop();assert.equal(cleared,true);
  } finally {globalThis.setInterval=savedSet;globalThis.clearInterval=savedClear;}
});
