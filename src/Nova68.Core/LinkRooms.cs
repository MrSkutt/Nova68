using System.Text;
using System.Threading.Channels;

namespace Nova68.Core;

/// <summary>
/// Where the link's machines meet (HOST_OPEN of link://…): the same for those on one computer
/// (<see cref="Switchboard"/>) and for those over the internet (nova68-relay's /relay/link, which is
/// built with this file too, so nothing else of the machine's is used here).
/// </summary>
/// <remarks>
/// <para>Two kinds of meeting. A <b>cable</b> (no places given) joins two that give the same name: when both are
/// there each is told so, and from then on the bytes go through as they are; one going away ends the other's.
/// A third waits for a fourth.</para>
/// <para>A <b>room</b> (2–16 places) is open to whoever gives its name, at once, and what one writes all the
/// others read, in the same order everyone. A machine writes messages: a length (1–255) and as many bytes. It
/// reads them with the sender's number (1–16) first: number, length, bytes. Number 0 is the room's own news, two
/// bytes: <see cref="You"/> n (your number, first of all), <see cref="Here"/> n (one that is there, or came),
/// <see cref="Gone"/> n (one that went: nothing of theirs comes after it). A length of 0 is a word to the room:
/// the next byte is the number of one to put out, heeded when nothing has come from it for
/// <see cref="SilentFor"/>. A room that is full: another of the same name.</para>
/// </remarks>
#if NOVA68_RELAY
internal
#else
public
#endif
sealed class LinkRooms
{
    /// <summary>The room's news (a message from number 0): your own number; one that is there; one that went.</summary>
    public const byte You = 1, Here = 2, Gone = 3;

    public const int NameMax = 64, PlacesMax = 16;

    /// <summary>How long one says nothing before another may put it out.</summary>
    public TimeSpan SilentFor { get; init; } = TimeSpan.FromSeconds(8);

    /// <summary>The most bytes a second from one machine, over time (0: as many as come).</summary>
    public int BytesPerSecond { get; init; }

    /// <summary>The bytes kept for a machine that does not read; more, and it is put out.</summary>
    public int KeptMax { get; init; } = 256 << 10;

    /// <summary>One machine's end, as the rooms see it.</summary>
    public interface IEnd
    {
        /// <summary>It is linked now (said once, before anything is sent).</summary>
        Task Linked(CancellationToken cancel);

        Task Send(ReadOnlyMemory<byte> bytes, CancellationToken cancel);

        /// <summary>What has come → how much; 0 when it has ended.</summary>
        ValueTask<int> Receive(Memory<byte> into, CancellationToken cancel);

        /// <summary>Nothing more will be sent.</summary>
        Task EndSending();
    }

    /// <summary>Whether the name is one a link can have: 1–64 letters, digits, '-', '_' and '.'.</summary>
    public static bool IsName(string name) =>
        name.Length is > 0 and <= NameMax && name.All(c => c is (>= 'a' and <= 'z') or (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '-' or '_' or '.');

    /// <summary>Whether so many places are a room's, or none: a cable's.</summary>
    public static bool IsPlaces(int places) => places is 0 or >= 2 and <= PlacesMax;

    private sealed class Member(CancellationTokenSource gone)
    {
        public readonly Channel<byte[]> Out = Channel.CreateUnbounded<byte[]>(new UnboundedChannelOptions { SingleReader = true });
        public readonly CancellationTokenSource Gone = gone;
        public Meeting Meeting = null!;
        public int Number;                              // 1 …
        public int Kept;                                // bytes waiting to be sent to it
        public long Heard = Environment.TickCount64;
        public bool Left;
    }

    private sealed class Meeting(string name, int places)
    {
        public readonly string Name = name;
        public readonly bool Room = places > 0;
        public readonly Member?[] Members = new Member?[places > 0 ? places : 2];
        public bool Begun;                              // (a cable's: both have been there)
        public int Count => Members.Count(m => m is not null);
        public bool Open => !Begun && Members.Contains(null);
    }

    private readonly Lock _lock = new();
    private readonly List<Meeting> _meetings = [];

    /// <summary>How many meetings there are now, and machines in them.</summary>
    public (int Meetings, int Machines) Now
    {
        get { lock (_lock) return (_meetings.Count, _meetings.Sum(m => m.Count)); }
    }

    /// <summary>A machine's whole stay: in the meeting called <paramref name="name"/> until it goes, is put out, or
    /// <paramref name="stop"/>. <paramref name="told"/> is given what happens, for a log.</summary>
    public async Task Serve(IEnd end, string name, int places, Action<string>? told, CancellationToken stop)
    {
        if (!IsName(name) || !IsPlaces(places)) throw new ArgumentException("not a link's name");
        using var gone = CancellationTokenSource.CreateLinkedTokenSource(stop);
        var me = new Member(gone);
        lock (_lock)
        {
            Enter(me, name, places);
            told?.Invoke($"in, number {me.Number} of {me.Meeting.Count}");
        }
        var sending = Sending(end, me);
        try { await Receiving(end, me); }
        catch (Exception) { }                           // (it broke, or was put out)
        lock (_lock) Leave(me);
        gone.CancelAfter(TimeSpan.FromSeconds(5));      // (what is still to go to it, a moment)
        await sending;
        told?.Invoke("out");
    }

    // Into the first meeting of the name with a place, or a new one: the lowest number free. (locked)
    private void Enter(Member me, string name, int places)
    {
        var meeting = _meetings.Find(m => m.Open && m.Name == name && (m.Room ? m.Members.Length : 0) == places);
        if (meeting is null) _meetings.Add(meeting = new Meeting(name, places));
        me.Meeting = meeting;
        me.Number = Array.IndexOf(meeting.Members, null) + 1;
        meeting.Members[me.Number - 1] = me;
        if (!meeting.Room)
        {
            if (meeting.Open) return;                   // (the first waits)
            meeting.Begun = true;
            foreach (var m in meeting.Members) Put(m!, []);
            return;
        }
        Put(me, []);
        Put(me, [0, 2, You, (byte)me.Number]);
        foreach (var m in meeting.Members)
        {
            if (m is null || m == me) continue;
            Put(me, [0, 2, Here, (byte)m.Number]);
            Put(m, [0, 2, Here, (byte)me.Number]);
        }
    }

    // Out of its meeting, the others told; a cable's other end is ended. (locked)
    private void Leave(Member me)
    {
        if (me.Left) return;
        me.Left = true;
        me.Out.Writer.TryComplete();
        var meeting = me.Meeting;
        meeting.Members[me.Number - 1] = null;
        foreach (var m in meeting.Members.ToArray())
        {
            if (m is null) continue;
            if (meeting.Room) Put(m, [0, 2, Gone, (byte)me.Number]);
            else m.Out.Writer.TryComplete();
        }
        if (meeting.Count == 0) _meetings.Remove(meeting);
    }

    // Bytes for one machine (none: it is linked); one that has too much waiting is put out. (locked)
    private void Put(Member to, byte[] bytes)
    {
        if (!to.Out.Writer.TryWrite(bytes)) return;
        if (Interlocked.Add(ref to.Kept, bytes.Length) > KeptMax) _ = to.Gone.CancelAsync();
    }

    private static async Task Sending(IEnd end, Member me)
    {
        try
        {
            await foreach (var bytes in me.Out.Reader.ReadAllAsync(me.Gone.Token))
            {
                if (bytes.Length == 0) await end.Linked(me.Gone.Token);
                else await end.Send(bytes, me.Gone.Token);
                Interlocked.Add(ref me.Kept, -bytes.Length);
            }
            await end.EndSending();                     // (the last sent: its end sees that no more comes …
            me.Gone.CancelAfter(TimeSpan.FromSeconds(30));   // … and goes; if it does not, it is let go)
        }
        catch (Exception) { me.Gone.Cancel(); }
    }

    private async Task Receiving(IEnd end, Member me)
    {
        var buffer = new byte[4096];
        var message = new byte[2 + 255];                // from whom, how long, and the bytes
        var have = 1;
        var word = false;                               // (a length of 0 came: the next is a word to the room)
        double allowed = BytesPerSecond * 2.0;
        var last = Environment.TickCount64;
        while (true)
        {
            var n = await end.Receive(buffer, me.Gone.Token);
            if (n == 0) return;
            lock (_lock)
            {
                if (me.Left) return;
                me.Heard = Environment.TickCount64;
                if (!me.Meeting.Room)
                {
                    if (!me.Meeting.Begun) return;      // (it says nothing before it is linked)
                    foreach (var m in me.Meeting.Members)
                        if (m is not null && m != me) Put(m, buffer[..n]);
                }
                else foreach (var b in buffer.AsSpan(0, n))
                {
                    if (word)
                    {
                        word = false;
                        PutOut(me, b);
                        continue;
                    }
                    message[have++] = b;
                    if (have == 2 && b == 0) { word = true; have = 1; }
                    if (have < 2 || have < 2 + message[1]) continue;
                    message[0] = (byte)me.Number;
                    foreach (var m in me.Meeting.Members)
                        if (m is not null && m != me) Put(m, message[..have]);
                    have = 1;
                }
            }
            if (BytesPerSecond == 0) continue;
            var now = Environment.TickCount64;
            allowed = Math.Min(allowed + (now - last) * BytesPerSecond / 1000.0, BytesPerSecond * 2.0) - n;
            last = now;
            if (allowed < 0) await Task.Delay(TimeSpan.FromSeconds(-allowed / BytesPerSecond), me.Gone.Token);   // (its own way there fills up)
        }
    }

    // One that has said nothing for a while put out, asked by another: its place is free, the others told. (locked)
    private void PutOut(Member me, int number)
    {
        var members = me.Meeting.Members;
        if (number < 1 || number > members.Length || members[number - 1] is not { } m || m == me) return;
        if (Environment.TickCount64 - m.Heard < SilentFor.TotalMilliseconds) return;
        Leave(m);
        _ = m.Gone.CancelAsync();
    }

    /// <summary>A line (without its \n) read a byte at a time, so that nothing after it is taken; null at the end.</summary>
    public static async Task<string?> Line(Stream stream, CancellationToken cancel)
    {
        var line = new StringBuilder();
        var one = new byte[1];
        while (line.Length <= NameMax + 16)
        {
            if (await stream.ReadAsync(one, cancel) == 0) return null;
            if (one[0] == '\n') return line.ToString();
            line.Append((char)one[0]);
        }
        return null;
    }
}
