using Nova68.Core;

namespace Nova68.Printer;

/// <summary>
/// A 9-pin dot matrix printer's sound, made from its job as it plays (nothing is worked out ahead, so a
/// long printout is heard at once): each column of pins a hard, short blow, and what it sets ringing —
/// the head and its pins (bright, 2.6–8 kHz, gone in a few milliseconds) and the platen, the frame and
/// the hollow plastic case round them (300 Hz – 2 kHz, longer), so that the pins struck some 700 times
/// a second as the head goes are a rasp with a body under it, not a whistle; no two blows quite alike.
/// The carriage's stepper motor hums under the pins and, taking the carriage to where a line starts, runs up, whines
/// and slows to a knock; the paper's motor ratchets it on, a click a step (1/216 inch), with a clunk as
/// it takes up the slack and the paper's rustle. The head is heard where it is, left to right.
/// A 24-pin head's thinner pins strike more often and each more lightly: higher, closer to a hiss,
/// and not as loud.
/// A laser printer strikes nothing: its fan, the mirror's motor run up to a thin whine before the
/// first sheet and down after the last, a clack as each sheet is taken in, the gears and rollers
/// that take it through, the paper's rustle as it comes out and a soft flop as it is laid in the tray.
/// </summary>
public sealed class PrinterSound : ISoundSource
{
    public const int SampleRate = 44100;
    private const float Sr = SampleRate;

    // What a blow of the pins rings: the frequency, how loud, how long it rings (r a sample)
    private static readonly (float Hz, float Gain, float R)[] HeadModes =
        [(2650, 0.8f, 0.9930f), (3500, 1f, 0.9925f), (4125, 0.9f, 0.9925f), (5200, 0.55f, 0.992f), (6500, 0.35f, 0.991f), (8200, 0.2f, 0.990f)];
    private static readonly (float Hz, float Gain, float R)[] BodyModes =
        [(310, 0.35f, 0.9982f), (540, 0.7f, 0.9976f), (870, 0.9f, 0.9968f), (1340, 1f, 0.996f), (1900, 0.8f, 0.995f)];
    // … and a step of the paper's motor: its gears and the platen
    private static readonly (float Hz, float Gain, float R)[] FeedModes =
        [(190, 0.5f, 0.9975f), (430, 1f, 0.996f), (980, 0.8f, 0.994f), (2300, 0.45f, 0.991f), (3900, 0.2f, 0.988f)];

    private const float CarriageHum = 240, ReturnHum = 520, FeedHum = 205;     // the motors' hums, at their speeds (Hz)
    private const float StepsAnInch = 216;                                       // the paper's motor: a step 1/216 inch

    private readonly PrintJob _job;
    private readonly long _frames;
    private readonly bool _fine;                                                 // a 24-pin head
    private readonly bool _laser;                                                // none: a laser printer
    private Bank _gears = null!, _flop = null!;
    private float _fan, _fanLowL, _fanLowR, _fanLow2L, _fanLow2R, _mirror, _gearGain, _gearLow, _out, _outLow;
    private double _mirrorPhase, _gearPhase, _bladePhase;
    private int _taken;

    // Where it is: the sample, the next dot, pass, return and feed, and all that rings
    private long _at;
    private int _dot, _pass, _return, _feed;
    private Random _rng = new(68);
    private Bank _headL = null!, _headR = null!, _bodyL = null!, _bodyR = null!, _feedBank = null!, _knock = null!, _clunk = null!;
    private readonly float[] _blowL = new float[8], _blowR = new float[8];       // the blows still to come (a ring)
    private readonly float[] _roomL = new float[1024], _roomR = new float[1024]; // what the room gives back
    private float _headX, _motorGain, _motorHz, _feedGain, _rustle, _rustleLow, _low, _low2, _feedLow, _feedLow2, _roomLow;
    private double _motorPhase, _feedPhase, _feedHumPhase, _mainsPhase;
    private bool _returning, _feeding;

    public PrinterSound(PrintJob job)
    {
        _job = job;
        _fine = job.Pins == 24;
        _laser = job.Laser;
        _frames = (long)Math.Min((job.Duration + 0.6) * SampleRate, SampleRate * 900.0);
        Rewind();
    }

    public int Rate => SampleRate;
    public long Frames => _frames;
    public void Dispose() { }

    public void Rewind()
    {
        _at = 0;
        _dot = _pass = _return = _feed = 0;
        _rng = new Random(68);
        _headL = new Bank(HeadModes, _fine ? 1.3f : 1f); _headR = new Bank(HeadModes, _fine ? 1.317f : 1.013f);
        _bodyL = new Bank(BodyModes, 1f); _bodyR = new Bank(BodyModes, 0.985f);
        _feedBank = new Bank(FeedModes, 1f);
        _knock = new Bank([(95, 1f, 0.9967f), (160, 0.4f, 0.995f)], 1f);
        _clunk = new Bank([(130, 1f, 0.995f), (260, 0.5f, 0.993f), (610, 0.3f, 0.99f)], 1f);
        Array.Clear(_blowL); Array.Clear(_blowR); Array.Clear(_roomL); Array.Clear(_roomR);
        _headX = PrintJob.LeftMargin;
        _motorGain = _motorHz = _feedGain = _rustle = _rustleLow = _low = _low2 = _feedLow = _feedLow2 = _roomLow = 0;
        _motorPhase = _feedPhase = _feedHumPhase = _mainsPhase = 0;
        _returning = _feeding = false;
        _gears = new Bank([(420, 0.6f, 0.9955f), (780, 1f, 0.994f), (1250, 0.7f, 0.992f), (2100, 0.3f, 0.99f)], 1f);
        _flop = new Bank([(70, 1f, 0.9975f), (140, 0.5f, 0.996f)], 1f);
        _fan = _fanLowL = _fanLowR = _fanLow2L = _fanLow2R = _mirror = _gearGain = _gearLow = _out = _outLow = 0;
        _mirrorPhase = _gearPhase = _bladePhase = 0;
        _taken = 0;
    }

    // A laser printer: nothing struck
    private int ReadLaser(short[] stereo, int n)
    {
        var feeds = _job.Feeds;
        var end = (float)_job.Duration;
        for (var i = 0; i < n; i++, _at++)
        {
            var t = _at / Sr;
            var on = t < end - 0.7f;                                            // (its motors run down at the end)

            // The fan: air, a little of its blades; the mirror's motor: run up (heard rising), a thin whine, run down
            _fan += ((on ? 1 : 0.25f) - _fan) * 0.00008f;
            float nl = Noise(), nr = Noise();
            _fanLowL += (nl - _fanLowL) * 0.09f; _fanLow2L += (_fanLowL - _fanLow2L) * 0.09f;
            _fanLowR += (nr - _fanLowR) * 0.09f; _fanLow2R += (_fanLowR - _fanLow2R) * 0.09f;
            _bladePhase += 148.0 * _fan / Sr;
            _bladePhase -= Math.Floor(_bladePhase);
            var blades = MathF.Sin((float)(_bladePhase * Math.PI * 2)) * 0.012f * _fan;
            _mirror += ((on ? 1 : 0) - _mirror) * (on ? 0.000035f : 0.00012f);
            _mirrorPhase += 2350.0 * _mirror / Sr;
            _mirrorPhase -= Math.Floor(_mirrorPhase);
            var whine = (MathF.Sin((float)(_mirrorPhase * Math.PI * 2)) * 0.011f + MathF.Sin((float)(_mirrorPhase * Math.PI * 4)) * 0.004f)
                * MathF.Min(1, _mirror * 3);

            // A sheet: taken in (a clack, and its release), through the gears and rollers, out: its rustle, and laid down
            while (_feed < feeds.Count && feeds[_feed].T1 <= t)
            {
                _flop.Strike(0.5f);
                _out = 1.6f;
                _feed++;
                _taken = 0;
            }
            float through = 0;
            if (_feed < feeds.Count)
            {
                var f = feeds[_feed];
                if (_taken == 0 && t >= f.T0 - 0.55f) { _clunk.Strike(0.9f); _taken = 1; }
                if (_taken == 1 && t >= f.T0 - 0.3f) { _clunk.Strike(0.45f); _taken = 2; }
                if (t >= f.T0 - 0.6f) through = Trapezoid(t, f.T0 - 0.6f, f.T1 + 0.15f, 0.12f);
                if (t >= f.T0) _out += (1 - _out) * 0.0004f;
            }
            _gearGain += (through - _gearGain) * 0.003f;
            _gearPhase += 310.0 * (0.4f + 0.6f * _gearGain) / Sr * (1 + 0.2f * Noise());
            float tooth = 0;
            if (_gearPhase >= 1) { _gearPhase -= 1; tooth = (0.6f + 0.6f * (float)_rng.NextDouble()) * _gearGain; }
            _gearLow += ((float)(_gearPhase * 2 - 1) - _gearLow) * 0.08f;
            var gears = _gears.Step(tooth) * 0.045f + _gearLow * _gearGain * 0.02f;
            _out *= 0.99992f;
            if (_feed >= feeds.Count || t < feeds[_feed].T0) _out *= 0.9996f;
            var paperNoise = Noise();
            _outLow += (paperNoise - _outLow) * 0.3f;
            var rustle = (paperNoise - _outLow) * MathF.Min(1.6f, _out) * 0.02f;
            var middle = whine + blades + gears + rustle + _clunk.Step(0) * 0.42f + _flop.Step(0) * 0.25f;

            _mainsPhase += 50.0 / Sr;
            _mainsPhase -= Math.Floor(_mainsPhase);
            middle += MathF.Sin((float)(_mainsPhase * Math.PI * 4)) * 0.006f;
            var left = middle + _fanLow2L * _fan * 0.5f;
            var right = middle + _fanLow2R * _fan * 0.5f;
            var at = (int)(_at & 1023);
            _roomLow += ((_roomL[(at - 487) & 1023] + _roomR[(at - 613) & 1023]) * 0.5f - _roomLow) * 0.3f;
            _roomL[at] = left + _roomLow * 0.2f;
            _roomR[at] = right + _roomLow * 0.2f;
            left += _roomR[(at - 613) & 1023] * 0.16f + _roomLow * 0.12f;
            right += _roomL[(at - 487) & 1023] * 0.16f + _roomLow * 0.12f;
            stereo[2 * i] = (short)(MathF.Tanh(left * 0.9f) * 30000);
            stereo[2 * i + 1] = (short)(MathF.Tanh(right * 0.9f) * 30000);
        }
        return n;
    }

    public int Read(short[] stereo, int frames)
    {
        var n = (int)Math.Min(frames, _frames - _at);
        if (n <= 0) return 0;
        if (_laser) return ReadLaser(stereo, n);
        var dots = _job.Dots;
        var passes = _job.Passes;
        var returns = _job.Returns;
        var feeds = _job.Feeds;
        for (var i = 0; i < n; i++, _at++)
        {
            var t = _at / Sr;
            var slot = (int)(_at & 7);

            // The carriage: on a pass (its motor a quiet hum under the pins), or brought back (run up, a whine, slowed: then a knock)
            while (_pass < passes.Count && passes[_pass].T1 <= t) { _headX = passes[_pass].X1; _pass++; }
            while (_return < returns.Count && returns[_return].T1 <= t)
            {
                _headX = returns[_return].X1;
                if (_returning) _knock.Strike(0.15f + 0.9f * MathF.Min(1, (returns[_return].T1 - returns[_return].T0) * 4));     // (a short way: hardly a knock)
                _returning = false;
                _return++;
            }
            float motor = 0, hum = _motorHz;
            if (_return < returns.Count && t >= returns[_return].T0)
            {
                var r = returns[_return];
                var shape = Trapezoid(t, r.T0, r.T1, 0.07f);
                _headX = r.X0 + (r.X1 - r.X0) * Along(t, r.T0, r.T1, 0.07f);
                hum = CarriageHum * 0.7f + (ReturnHum - CarriageHum * 0.7f) * shape;
                motor = 0.16f + 0.1f * shape;
                _returning = true;
            }
            else if (_pass < passes.Count && t >= passes[_pass].T0)
            {
                var p = passes[_pass];
                _headX = p.X0 + (p.X1 - p.X0) * (t - p.T0) / MathF.Max(1e-6f, p.T1 - p.T0);
                hum = CarriageHum * (0.8f + 0.2f * Trapezoid(t, p.T0, p.T1, 0.03f));
                motor = 0.035f;
            }
            _motorGain += (motor - _motorGain) * (motor > _motorGain ? 0.004f : 0.006f);
            _motorHz += (hum - _motorHz) * 0.01f;
            _motorPhase += _motorHz / Sr;
            _motorPhase -= Math.Floor(_motorPhase);
            var saw = (float)(_motorPhase * 2 - 1) + Noise() * 0.1f;        // (a closed hum: a buzz softened twice)
            _low += (saw - _low) * 0.2f;
            _low2 += (_low - _low2) * 0.2f;
            var carriage = _low2 * _motorGain;

            // The pins: each column struck as the head is there, the more pins the harder
            while (_dot < dots.Count && dots[_dot].Time * Sr <= _at)
            {
                var time = dots[_dot].Time;
                var x = dots[_dot].X;
                var pins = 0;
                while (_dot < dots.Count && dots[_dot].Time == time) { pins++; _dot++; }
                var blow = (_fine ? 0.3f + 0.04f * pins : 0.4f + 0.11f * pins) * (0.8f + 0.4f * (float)_rng.NextDouble());
                var (l, r) = Pan(x);
                for (var k = 0; k < 3; k++)                                  // (a hard, short blow: a third of its length each sample)
                {
                    var e = Noise() * (1 - k / 3f) * blow;
                    if (k == 0) e += blow * 0.6f;
                    _blowL[(slot + k) & 7] += e * l;
                    _blowR[(slot + k) & 7] += e * r;
                }
            }
            float bl = _blowL[slot], br = _blowR[slot];
            _blowL[slot] = _blowR[slot] = 0;
            var body = _fine ? 0.09f : 0.32f;
            var pinsL = _headL.Step(bl) * 0.85f + _bodyL.Step(bl) * body + bl * 0.15f;
            var pinsR = _headR.Step(br) * 0.85f + _bodyR.Step(br) * body + br * 0.15f;

            // The paper: its motor a step at a time, a clunk as it starts and stops, the paper's rustle
            while (_feed < feeds.Count && feeds[_feed].T1 <= t)
            {
                if (_feeding) _clunk.Strike(0.35f);
                _feeding = false;
                _feed++;
            }
            float feedSpeed = 0;
            if (_feed < feeds.Count && t >= feeds[_feed].T0)
            {
                var f = feeds[_feed];
                if (!_feeding) _clunk.Strike(0.6f + 0.25f * Noise());
                _feeding = true;
                feedSpeed = PrintJob.FeedSpeed * (0.55f + 0.45f * Trapezoid(t, f.T0, f.T1, 0.04f));
            }
            float step = 0;
            if (feedSpeed > 0)
            {
                _feedPhase += StepsAnInch * feedSpeed / Sr * (1 + 0.25f * Noise());    // (its steps not quite even: gears)
                if (_feedPhase >= 1) { _feedPhase -= 1; step = 0.7f + 0.5f * (float)_rng.NextDouble(); }
            }
            _feedGain += ((feedSpeed > 0 ? 1 : 0) - _feedGain) * 0.006f;
            _feedHumPhase += FeedHum * (feedSpeed > 0 ? feedSpeed / PrintJob.FeedSpeed : 0.6f) / Sr;
            _feedHumPhase -= Math.Floor(_feedHumPhase);
            _feedLow += ((float)(_feedHumPhase * 2 - 1) - _feedLow) * 0.2f;
            _feedLow2 += (_feedLow - _feedLow2) * 0.2f;
            var noise = Noise();
            _rustleLow += (noise - _rustleLow) * 0.35f;
            _rustle += (_feedGain - _rustle) * 0.002f;
            var paper = _feedBank.Step(step) * 0.09f + _feedLow2 * _feedGain * 0.05f + (noise - _rustleLow) * _rustle * 0.035f
                + _clunk.Step(0) * 0.5f;

            // All of it: the head where it is, the paper and the knock in the middle; the mains' hum, hardly heard
            _mainsPhase += 50.0 / Sr;
            _mainsPhase -= Math.Floor(_mainsPhase);
            var mains = MathF.Sin((float)(_mainsPhase * Math.PI * 4)) * 0.004f + MathF.Sin((float)(_mainsPhase * Math.PI * 2)) * 0.003f;
            var (cl, cr) = Pan(_headX);
            var knock = _knock.Step(0) * 0.3f;
            var left = pinsL * 0.3f + carriage * cl * 1.4f + paper + knock + mains;
            var right = pinsR * 0.3f + carriage * cr * 1.4f + paper + knock + mains;

            // … and a little of the room it stands in: the desk and the wall behind it
            var at = (int)(_at & 1023);
            _roomLow += ((_roomL[(at - 487) & 1023] + _roomR[(at - 613) & 1023]) * 0.5f - _roomLow) * 0.3f;
            _roomL[at] = left + _roomLow * 0.2f;
            _roomR[at] = right + _roomLow * 0.2f;
            left += _roomR[(at - 613) & 1023] * 0.16f + _roomLow * 0.12f;
            right += _roomL[(at - 487) & 1023] * 0.16f + _roomLow * 0.12f;

            stereo[2 * i] = (short)(MathF.Tanh(left * 0.9f) * 30000);
            stereo[2 * i + 1] = (short)(MathF.Tanh(right * 0.9f) * 30000);
        }
        return n;
    }

    private float Noise() => (float)(_rng.NextDouble() * 2 - 1);

    // How loud at the left and the right what is at x across the paper is (the printer in front: not far apart)
    private static (float L, float R) Pan(float x)
    {
        var p = Math.Clamp((x - PrintJob.PaperWidth / 2) / (PrintJob.PaperWidth / 2), -1, 1) * 0.55f;
        var a = (p + 1) * MathF.PI / 4;
        return (MathF.Cos(a) * 1.414f, MathF.Sin(a) * 1.414f);
    }

    // A motor's speed between t0 and t1: run up over RAMP seconds, full, slowed again (0 … 1)
    private static float Trapezoid(float t, float t0, float t1, float ramp)
    {
        ramp = MathF.Min(ramp, (t1 - t0) / 3);
        if (ramp <= 0) return 1;
        return Math.Clamp(MathF.Min((t - t0) / ramp, (t1 - t) / ramp), 0, 1);
    }

    // … and how far it has come by then (0 … 1)
    private static float Along(float t, float t0, float t1, float ramp)
    {
        var length = t1 - t0;
        if (length <= 0) return 1;
        ramp = MathF.Min(ramp, length / 3);
        var u = Math.Clamp(t - t0, 0, length);
        var whole = length - ramp;                                              // (the trapezoid's area)
        float gone;
        if (u < ramp) gone = u * u / (2 * ramp);
        else if (u < length - ramp) gone = ramp / 2 + (u - ramp);
        else { var left = length - u; gone = whole - left * left / (2 * ramp); }
        return gone / whole;
    }

    /// <summary>What rings when it is struck: two-pole resonators, each ringing at its frequency and dying by its r a sample.</summary>
    private sealed class Bank
    {
        private readonly float[] _a1, _a2, _gain, _y1, _y2;
        private float _struck;

        public Bank((float Hz, float Gain, float R)[] modes, float tune)
        {
            var n = modes.Length;
            _a1 = new float[n]; _a2 = new float[n]; _gain = new float[n]; _y1 = new float[n]; _y2 = new float[n];
            for (var i = 0; i < n; i++)
            {
                var w = 2 * MathF.PI * modes[i].Hz * tune / Sr;
                _a1[i] = 2 * modes[i].R * MathF.Cos(w);
                _a2[i] = -modes[i].R * modes[i].R;
                _gain[i] = modes[i].Gain * MathF.Sin(w);                        // (as loud whatever its frequency)
            }
        }

        /// <summary>Struck: heard from the next step.</summary>
        public void Strike(float how) => _struck += how;

        public float Step(float x)
        {
            x += _struck;
            _struck = 0;
            var sum = 0f;
            for (var i = 0; i < _a1.Length; i++)
            {
                var y = x * _gain[i] + _a1[i] * _y1[i] + _a2[i] * _y2[i];
                _y2[i] = _y1[i];
                _y1[i] = y;
                sum += y;
            }
            return sum;
        }
    }
}
