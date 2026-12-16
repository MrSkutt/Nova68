using System.Net;
using System.Net.Sockets;
using Nova68.Core;
using Nova68.Ssh;

namespace Nova68.Tests;

/// <summary>What of SSH can be tried without a server: SFTP's pages around it, the keys found.</summary>
public sealed class SshTests
{
    private sealed class Inner : INetPages
    {
        public readonly List<string> Asked = [];
        public Task<NetPage> FetchAsync(string url, string? query, CancellationToken cancel)
        {
            Asked.Add(url);
            return Task.FromResult(new NetPage(url, NetPageKind.Page, "# inner\n"));
        }
    }

    [Fact]
    public async Task SFTP_pages_are_its_own_the_rest_the_inner_ones_and_what_goes_wrong_a_page()
    {
        var known = Path.Combine(Path.GetTempPath(), $"nova68-known-{Guid.NewGuid():N}");
        var inner = new Inner();
        var pages = new SftpPages(inner, known);
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(30));
        var page = await pages.FetchAsync("gemini://a.example/", null, timeout.Token);
        Assert.Equal("# inner\n", page.Markdown);
        Assert.Equal(["gemini://a.example/"], inner.Asked);

        page = await pages.FetchAsync("sftp://files.example/pub/", null, timeout.Token);
        Assert.Contains("# Whose?", page.Markdown);
        Assert.Empty(inner.Asked.Skip(1));

        var closed = new TcpListener(IPAddress.Loopback, 0);
        closed.Start();
        var port = ((IPEndPoint)closed.LocalEndpoint).Port;
        closed.Stop();                                                       // (nobody answers there)
        page = await pages.FetchAsync($"sftp://ada:secret@127.0.0.1:{port}/", null, timeout.Token);
        Assert.Contains("Could not connect", page.Markdown);
        Assert.Equal($"sftp://ada@127.0.0.1:{port}/", page.Url);              // (no password in it)
        Assert.False(File.Exists(known));
    }

    [Fact]
    public void Keys_that_cannot_be_read_are_passed_over()
    {
        var folder = Directory.CreateTempSubdirectory("nova68-ssh").FullName;
        var was = SshKeys.Folder;
        try
        {
            SshKeys.Folder = folder;
            Assert.Empty(SshKeys.Files());
            File.WriteAllText(Path.Combine(folder, "id_ed25519"), "not a key");
            File.WriteAllText(Path.Combine(folder, "id_rsa"), "-----BEGIN OPENSSH PRIVATE KEY-----\nbroken\n-----END OPENSSH PRIVATE KEY-----\n");
            Assert.Equal(2, SshKeys.Files().Count);
            foreach (var file in SshKeys.Files())
            {
                Assert.Null(SshKeys.Open(file, null, out var locked));
                Assert.False(locked);
            }
        }
        finally
        {
            SshKeys.Folder = was;
            Directory.Delete(folder, true);
        }
    }
}
