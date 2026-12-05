// The machine's sound: each frame's stereo samples (interleaved floats) arrive from the
// page and are played in order. The queue is kept short so the sound follows the picture:
// what comes when it is full is dropped, and after running dry it fills a little first.

const MAX_QUEUED = 0.1;      // seconds
const PRIME = 0.035;         // seconds queued before playing (again)

class NovaAudio extends AudioWorkletProcessor {
  constructor() {
    super();
    this.chunks = [];
    this.offset = 0;          // in the first chunk, in floats
    this.queued = 0;          // frames (sample pairs)
    this.playing = false;
    this.port.onmessage = e => {
      const chunk = e.data;
      if (this.queued > MAX_QUEUED * sampleRate) return;
      this.chunks.push(chunk);
      this.queued += chunk.length / 2;
    };
  }

  process(_, outputs) {
    const [left, right] = outputs[0];
    if (!this.playing && this.queued >= PRIME * sampleRate) this.playing = true;
    for (let i = 0; i < left.length; i++) {
      const chunk = this.chunks[0];
      if (!this.playing || !chunk) {
        left[i] = right[i] = 0;
        this.playing = false;
        continue;
      }
      left[i] = chunk[this.offset];
      right[i] = chunk[this.offset + 1];
      this.offset += 2;
      this.queued--;
      if (this.offset >= chunk.length) {
        this.chunks.shift();
        this.offset = 0;
      }
    }
    return true;
  }
}

registerProcessor('nova-audio', NovaAudio);
