namespace Nova68.Archives;

/// <summary>
/// LZHUF's adaptive Huffman tree (Haruhiko Okumura and Haruyasu Yoshizaki, 1988): 314 symbols (the 256
/// letters and 58 lengths of 3 to 60), each one's code changed as it is seen, the tree halved when its
/// root's count reaches 0x8000. LHarc's -lh1- and DMS's DEEP decode their letters and lengths with it,
/// and their positions with <see cref="Position"/>'s fixed codes.
/// </summary>
internal sealed class LzHuf
{
    public const int F = 60, Threshold = 2, NChar = 256 - Threshold + F, T = NChar * 2 - 1, R = T - 1, MaxFreq = 0x8000;
    private readonly ushort[] _freq = new ushort[T + 1];
    private readonly ushort[] _prnt = new ushort[T + NChar];
    private readonly ushort[] _son = new ushort[T];

    public LzHuf() => Start();

    /// <summary>The tree as it starts: each symbol seen once.</summary>
    public void Start()
    {
        for (var i = 0; i < NChar; i++)
        {
            _freq[i] = 1;
            _son[i] = (ushort)(i + T);
            _prnt[i + T] = (ushort)i;
        }
        for (int i = 0, j = NChar; j <= R; i += 2, j++)
        {
            _freq[j] = (ushort)(_freq[i] + _freq[i + 1]);
            _son[j] = (ushort)i;
            _prnt[i] = _prnt[i + 1] = (ushort)j;
        }
        _freq[T] = 0xFFFF;
        _prnt[R] = 0;
    }

    /// <summary>A symbol, its bits from the root down (each from <paramref name="bit"/>), then counted.</summary>
    public int Symbol(Func<int> bit)
    {
        int c = _son[R];
        while (c < T) c = _son[c + bit()];
        c -= T;
        Update(c);
        return c;
    }

    // (the positions' upper 6 bits from their first 8: how many values each code has, and its length)
    internal static readonly byte[] Code = Table([(32, 1), (16, 3), (8, 8), (4, 12), (2, 24), (1, 16)], code: true);
    internal static readonly byte[] Length = Table([(32, 3), (48, 4), (64, 5), (48, 6), (48, 7), (16, 8)], code: false);

    private static byte[] Table((int Each, int Count)[] runs, bool code)
    {
        var t = new List<byte>();
        var value = 0;
        foreach (var (each, count) in runs)
            if (code)
                for (var c = 0; c < count; c++, value++)
                    for (var k = 0; k < each; k++) t.Add((byte)value);
            else
                for (var k = 0; k < each; k++) t.Add((byte)count);
        return [.. t];
    }

    /// <summary>
    /// A position back: its upper 6 bits from a fixed code (from its first 8 bits), then its lower
    /// <paramref name="low"/> bits (6: LZHUF's and -lh1-'s 4 KB; 8: DMS's 16 KB); <paramref name="bits"/>
    /// reads so many.
    /// </summary>
    public static int Position(Func<int, int> bits, int low)
    {
        var i = bits(8);
        var c = Code[i] << low;
        var j = Length[i] - (8 - low);
        i = ((i << j) | bits(j)) & ((1 << low) - 1);
        return c | i;
    }

    private void Reconstruct()
    {
        var j = 0;
        for (var i = 0; i < T; i++)
            if (_son[i] >= T)
            {
                _freq[j] = (ushort)((_freq[i] + 1) / 2);
                _son[j] = _son[i];
                j++;
            }
        for (int i = 0, k2 = NChar; k2 < T; i += 2, k2++)
        {
            var f = _freq[k2] = (ushort)(_freq[i] + _freq[i + 1]);
            var k = k2 - 1;
            while (f < _freq[k]) k--;
            k++;
            var l = k2 - k;
            Array.Copy(_freq, k, _freq, k + 1, l);
            _freq[k] = f;
            Array.Copy(_son, k, _son, k + 1, l);
            _son[k] = (ushort)i;
        }
        for (var i = 0; i < T; i++)
        {
            var k = _son[i];
            if (k >= T) _prnt[k] = (ushort)i;
            else _prnt[k] = _prnt[k + 1] = (ushort)i;
        }
    }

    private void Update(int c)
    {
        if (_freq[R] == MaxFreq) Reconstruct();
        c = _prnt[c + T];
        do
        {
            var k = ++_freq[c];
            var l = c + 1;
            if (k > _freq[l])
            {
                while (k > _freq[++l]) { }
                l--;
                _freq[c] = _freq[l];
                _freq[l] = k;
                int i = _son[c];
                _prnt[i] = (ushort)l;
                if (i < T) _prnt[i + 1] = (ushort)l;
                int j = _son[l];
                _son[l] = (ushort)i;
                _prnt[j] = (ushort)c;
                if (j < T) _prnt[j + 1] = (ushort)c;
                _son[c] = (ushort)j;
                c = l;
            }
        } while ((c = _prnt[c]) != 0);
    }
}
