'use strict';
// Synthesized locally: three short chimes every four seconds. No audio downloads.
class CountdownAlarm {
  constructor({createContext, setRepeater = (callback, delay) => globalThis.setInterval(callback, delay),
               clearRepeater = id => globalThis.clearInterval(id),
               isVisible = () => document.visibilityState === 'visible', onStatus = () => {}} = {}) {
    this.createContext = createContext || (() => {
      const Context = globalThis.AudioContext || globalThis.webkitAudioContext;
      return Context ? new Context() : null;
    });
    this.setRepeater = setRepeater; this.clearRepeater = clearRepeater;
    this.isVisible = isVisible; this.onStatus = onStatus;
    this.context = null; this.active = false; this.repeater = null;
    this.nodes = new Set(); this.generation = 0;
  }
  async unlock() {
    try {
      // Must be called directly from Start/Continue/Preview on iPhone.
      if (globalThis.navigator?.audioSession) {
        try { globalThis.navigator.audioSession.type = 'playback'; } catch {}
      }
      if (!this.context) {
        this.context = this.createContext();
        if (this.context) this.context.onstatechange = () => this.onStatus(this.context.state === 'running');
      }
      if (!this.context) { this.onStatus(false); return false; }
      if (this.context.state !== 'running') await this.context.resume();
      const ready = this.context.state === 'running'; this.onStatus(ready); return ready;
    } catch { this.onStatus(false); return false; }
  }
  tone(frequency, volume, start) {
    const context = this.context, oscillator = context.createOscillator(), gain = context.createGain();
    const node = {oscillator, gain}; this.nodes.add(node);
    oscillator.type = 'sine'; oscillator.frequency.setValueAtTime(frequency, start);
    gain.gain.setValueAtTime(0, start);
    gain.gain.linearRampToValueAtTime(volume, start + .012);
    gain.gain.setValueAtTime(volume, start + .145);
    gain.gain.linearRampToValueAtTime(0, start + .20);
    oscillator.connect(gain); gain.connect(context.destination);
    oscillator.onended = () => { this.nodes.delete(node); oscillator.disconnect(); gain.disconnect(); };
    oscillator.start(start); oscillator.stop(start + .20);
  }
  async playRound(preview = false) {
    const generation = this.generation;
    if ((!this.active && !preview) || !this.isVisible()) return;
    if (!this.context) { this.onStatus(false); return; }
    try {
      if (this.context.state !== 'running') await this.context.resume();
      // A late resume must never restart sound after Stop/Reset.
      if (generation !== this.generation || (!this.active && !preview) || !this.isVisible()) return;
      if (this.context.state !== 'running') { this.onStatus(false); return; }
      this.onStatus(true);
      const now = this.context.currentTime + .02;
      for (const offset of [0, .34, .68]) {
        this.tone(880, .18, now + offset);
        this.tone(1760, .025, now + offset);
      }
    } catch { this.onStatus(false); }
  }
  start() {
    this.stop(); this.active = true;
    void this.playRound();
    this.repeater = this.setRepeater(() => { void this.playRound(); }, 4000);
  }
  stop() {
    this.active = false; this.generation++;
    if (this.repeater !== null) { this.clearRepeater(this.repeater); this.repeater = null; }
    for (const {oscillator, gain} of this.nodes) {
      try { oscillator.stop(); } catch {}
      try { oscillator.disconnect(); gain.disconnect(); } catch {}
    }
    this.nodes.clear();
  }
  async preview() {
    this.stop();
    const generation = this.generation;
    if (await this.unlock() && generation === this.generation) await this.playRound(true);
  }
}
if (typeof module !== 'undefined' && module.exports) module.exports = {CountdownAlarm};
else globalThis.CountdownAlarm = CountdownAlarm;
