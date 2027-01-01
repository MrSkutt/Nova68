using System.Diagnostics;
using System.IO.Ports;
using System.Text.RegularExpressions;

namespace Nova68.Floppy;

/// <summary>
/// A Greaseweazle's USB serial port. The port's speed means nothing to the bytes (it is USB all the way), but
/// the device takes it set to 10000 and back to 9600 as: forget what was underway.
/// </summary>
public sealed class SerialLine : IFluxLine
{
    private readonly SerialPort _port;

    public SerialLine(string name)
    {
        _port = new SerialPort(name, 9600) { ReadTimeout = 15000, WriteTimeout = 5000, DtrEnable = true, RtsEnable = true };
        _port.Open();
    }

    public void Write(ReadOnlySpan<byte> bytes)
    {
        var copy = bytes.ToArray();
        _port.Write(copy, 0, copy.Length);
    }

    public int Read(Span<byte> bytes)
    {
        var part = new byte[bytes.Length];
        var n = _port.Read(part, 0, part.Length);
        part.AsSpan(0, n).CopyTo(bytes);
        return n;
    }

    public void Reset()
    {
        _port.DiscardOutBuffer();
        _port.BaudRate = 10000;
        _port.BaudRate = 9600;
        _port.DiscardInBuffer();
        _port.Close();
        _port.Open();
    }

    public void Dispose() => _port.Dispose();

    /// <summary>
    /// The ports a Greaseweazle may be on. A Mac: the serial port of the USB device named so (ioreg). Linux:
    /// the ttyACM ports whose USB device is 1209:4d69. Windows: every COM port; the one that answers is it.
    /// </summary>
    public static IReadOnlyList<string> Ports()
    {
        var ports = new List<string>();
        try
        {
            if (OperatingSystem.IsMacOS())
            {
                using var ioreg = Process.Start(new ProcessStartInfo("/usr/sbin/ioreg", "-r -n Greaseweazle -l -w 0")
                    { RedirectStandardOutput = true, UseShellExecute = false });
                if (ioreg is null) return ports;
                var listing = ioreg.StandardOutput.ReadToEnd();
                ioreg.WaitForExit(5000);
                foreach (Match m in Regex.Matches(listing, "\"IOCalloutDevice\" = \"([^\"]+)\"")) ports.Add(m.Groups[1].Value);
            }
            else if (OperatingSystem.IsLinux())
            {
                foreach (var tty in Directory.Exists("/sys/class/tty") ? Directory.GetDirectories("/sys/class/tty", "ttyACM*") : [])
                {
                    var usb = Path.Combine(tty, "device", "..");
                    string Id(string file) => File.Exists(Path.Combine(usb, file)) ? File.ReadAllText(Path.Combine(usb, file)).Trim().ToLowerInvariant() : "";
                    if (Id("idVendor") == "1209" && Id("idProduct") == "4d69") ports.Add("/dev/" + Path.GetFileName(tty));
                }
            }
            else ports.AddRange(SerialPort.GetPortNames());
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or System.ComponentModel.Win32Exception or InvalidOperationException) { }
        return ports;
    }

    /// <summary>The Greaseweazle on a USB port.</summary>
    /// <exception cref="FloppyException">None is there, or it does not answer.</exception>
    public static Greaseweazle Open()
    {
        FloppyException? last = null;
        foreach (var name in Ports())
        {
            SerialLine? line = null;
            try
            {
                line = new SerialLine(name);
                return new Greaseweazle(line);
            }
            catch (FloppyException e) { last = e; line?.Dispose(); }
            catch (Exception e) when (e is IOException or UnauthorizedAccessException or InvalidOperationException or ArgumentException or TimeoutException)
            {
                last = new FloppyException(FloppyError.NoDevice, name + ": " + e.Message);
                line?.Dispose();
            }
        }
        throw last ?? new FloppyException(FloppyError.NoDevice, "no Greaseweazle is on a USB port");
    }
}
