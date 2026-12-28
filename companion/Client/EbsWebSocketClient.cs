using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using McAaCompanion.Models;

namespace McAaCompanion.Client;

public sealed class EbsWebSocketClient : IAsyncDisposable
{
    private readonly Uri _uri;
    private ClientWebSocket? _socket;
    private readonly SemaphoreSlim _sendLock = new(1, 1);

    public event Action<string>? CommandReceived;

    public EbsWebSocketClient(string ebsWsUrl, string channelId, string pairingToken)
    {
        var separator = ebsWsUrl.Contains('?') ? "&" : "?";
        _uri = new Uri($"{ebsWsUrl}{separator}channel={Uri.EscapeDataString(channelId)}&token={Uri.EscapeDataString(pairingToken)}");
    }

    public bool IsConnected => _socket?.State == WebSocketState.Open;

    public async Task ConnectWithRetryAsync(CancellationToken ct)
    {
        var delayMs = 1000;
        while (!ct.IsCancellationRequested)
        {
            try
            {
                _socket?.Dispose();
                _socket = new ClientWebSocket();
                await _socket.ConnectAsync(_uri, ct);
                Console.WriteLine($"[EBS] Connected to {_uri.GetLeftPart(UriPartial.Path)}");
                _ = Task.Run(() => ReceiveLoopAsync(_socket, ct), ct);
                return;
            }
            catch (Exception ex) when (!ct.IsCancellationRequested)
            {
                Console.WriteLine($"[EBS] Connection failed ({ex.Message}); retrying in {delayMs / 1000.0:F1}s...");
                await Task.Delay(delayMs, ct);
                delayMs = Math.Min(delayMs * 2, 5000);
            }
        }
    }

    public async Task SendSnapshotAsync(RunSnapshot snapshot, CancellationToken ct)
    {
        if (!IsConnected)
        {
            await ConnectWithRetryAsync(ct);
        }

        if (_socket == null || _socket.State != WebSocketState.Open) return;

        var envelope = JsonSerializer.Serialize(new
        {
            type = "snapshot",
            payload = snapshot
        });
        var bytes = Encoding.UTF8.GetBytes(envelope);

        await _sendLock.WaitAsync(ct);
        try
        {
            if (_socket.State == WebSocketState.Open)
            {
                await _socket.SendAsync(bytes, WebSocketMessageType.Text, endOfMessage: true, ct);
            }
        }
        catch (Exception ex)
        {
            Console.WriteLine($"[EBS] Send error ({ex.Message}); reconnecting on next tick...");
            _socket.Abort();
        }
        finally
        {
            _sendLock.Release();
        }
    }

    private async Task ReceiveLoopAsync(ClientWebSocket socket, CancellationToken ct)
    {
        var buffer = new byte[8192];
        try
        {
            while (socket.State == WebSocketState.Open && !ct.IsCancellationRequested)
            {
                var result = await socket.ReceiveAsync(buffer, ct);
                if (result.MessageType == WebSocketMessageType.Close) break;
                if (result.MessageType == WebSocketMessageType.Text)
                {
                    var text = Encoding.UTF8.GetString(buffer, 0, result.Count);
                    try
                    {
                        using var doc = JsonDocument.Parse(text);
                        if (doc.RootElement.TryGetProperty("command", out var cmdProp))
                        {
                            var cmd = cmdProp.GetString();
                            if (!string.IsNullOrWhiteSpace(cmd))
                            {
                                CommandReceived?.Invoke(cmd);
                            }
                        }
                    }
                    catch
                    {
                        // Ignore malformed messages
                    }
                }
            }
        }
        catch
        {
            // Connection closed; sender loop will reconnect
        }
    }

    public async ValueTask DisposeAsync()
    {
        if (_socket != null)
        {
            try
            {
                if (_socket.State == WebSocketState.Open)
                {
                    await _socket.CloseAsync(WebSocketCloseStatus.NormalClosure, "Shutdown", CancellationToken.None);
                }
            }
            catch
            {
                // Ignore shutdown exceptions
            }
            _socket.Dispose();
        }
        _sendLock.Dispose();
    }
}
