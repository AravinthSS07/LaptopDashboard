using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Net.WebSockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Threading;
using System.Threading.Tasks;
using Haukcode.Mdns;

namespace LaptopMonitor.Agent
{
    public sealed class LanServer : IDisposable
    {
        private readonly EventBridge _eventBridge;
        private readonly HardwareSampler _hardwareSampler;
        private readonly ConcurrentDictionary<string, ClientSession> _clients = new();

        private TcpListener? _tcpListener;
        private MdnsAdvertiser? _mdnsAdvertiser;
        private CancellationTokenSource? _serverCts;
        private CancellationTokenSource? _telemetryCts;
        private readonly object _loopLock = new();

        private string _pin = string.Empty;
        private int _port = -1;
        private bool _disposed;

        public string Pin => _pin;
        public int Port => _port;
        public int ConnectedClientsCount => _clients.Count;

        public event Action? OnClientsChanged;

        private static readonly JsonSerializerOptions _jsonOptions = new()
        {
            PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
            DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull
        };

        private sealed class ClientSession : IDisposable
        {
            public string Id { get; } = Guid.NewGuid().ToString("N");
            public WebSocket Socket { get; }
            public TcpClient TcpClient { get; }
            public string Mode { get; set; } = "notif_only";
            public SemaphoreSlim SendLock { get; } = new(1, 1);

            public ClientSession(WebSocket socket, TcpClient tcpClient)
            {
                Socket = socket;
                TcpClient = tcpClient;
            }

            public void Dispose()
            {
                try { Socket.Dispose(); } catch { }
                try { TcpClient.Dispose(); } catch { }
                try { SendLock.Dispose(); } catch { }
            }
        }

        public LanServer(EventBridge eventBridge, HardwareSampler hardwareSampler)
        {
            _eventBridge = eventBridge;
            _hardwareSampler = hardwareSampler;

            _pin = LoadOrCreatePin();

            // Hook EventBridge events for instantaneous broadcast
            _eventBridge.OnBatteryChanged += packet => _ = BroadcastToAllClientsAsync(packet);
            _eventBridge.OnVolumeChanged += packet => _ = BroadcastToAllClientsAsync(packet);
            _eventBridge.OnNotificationReceived += packet => _ = BroadcastToAllClientsAsync(packet);
            _eventBridge.OnMediaChanged += packet => _ = BroadcastToAllClientsAsync(packet);
        }

        public bool Start()
        {
            _serverCts = new CancellationTokenSource();

            for (int port = 8765; port <= 8770; port++)
            {
                if (TryStartListener(port))
                {
                    _port = port;
                    break;
                }
            }

            if (_tcpListener == null || _port == -1)
            {
                return false;
            }

            StartMdns();
            _ = AcceptConnectionsLoopAsync(_serverCts.Token);
            return true;
        }

        private bool TryStartListener(int port)
        {
            try
            {
                var listener = new TcpListener(IPAddress.IPv6Any, port);
                listener.Server.DualMode = true;
                listener.Start();
                _tcpListener = listener;
                return true;
            }
            catch
            {
                try
                {
                    var listener = new TcpListener(IPAddress.Any, port);
                    listener.Start();
                    _tcpListener = listener;
                    return true;
                }
                catch
                {
                    return false;
                }
            }
        }

        private void StartMdns()
        {
            try
            {
                string? localIp = GetLocalIpAddress();
                var properties = new Dictionary<string, string>();
                if (!string.IsNullOrEmpty(localIp))
                {
                    properties["ip"] = localIp;
                }

                var profile = new ServiceProfile(Environment.MachineName, "_laptopmon._tcp", (ushort)_port, properties);
                _mdnsAdvertiser = new MdnsAdvertiser(profile);
                _mdnsAdvertiser.Start();
            }
            catch
            {
                // Graceful fallback if mDNS cannot bind
            }
        }

        public static string? GetLocalIpAddress()
        {
            try
            {
                using var socket = new Socket(AddressFamily.InterNetwork, SocketType.Dgram, 0);
                socket.Connect("8.8.8.8", 65530);
                if (socket.LocalEndPoint is IPEndPoint ep)
                {
                    return ep.Address.ToString();
                }
            }
            catch { }

            try
            {
                var host = Dns.GetHostEntry(Dns.GetHostName());
                foreach (var ip in host.AddressList)
                {
                    if (ip.AddressFamily == AddressFamily.InterNetwork && !IPAddress.IsLoopback(ip))
                    {
                        return ip.ToString();
                    }
                }
            }
            catch { }

            return null;
        }

        private async Task AcceptConnectionsLoopAsync(CancellationToken ct)
        {
            while (!ct.IsCancellationRequested && _tcpListener != null)
            {
                try
                {
                    var tcpClient = await _tcpListener.AcceptTcpClientAsync(ct);
                    _ = ProcessTcpClientAsync(tcpClient, ct);
                }
                catch (OperationCanceledException) when (ct.IsCancellationRequested)
                {
                    break;
                }
                catch (ObjectDisposedException)
                {
                    break;
                }
                catch (SocketException) when (ct.IsCancellationRequested)
                {
                    break;
                }
                catch
                {
                    // Continue accepting requests
                }
            }
        }

        private async Task ProcessTcpClientAsync(TcpClient tcpClient, CancellationToken ct)
        {
            NetworkStream? stream = null;
            try
            {
                stream = tcpClient.GetStream();

                // Read HTTP request headers up to CRLFCRLF
                byte[] buffer = new byte[4096];
                int totalRead = 0;
                while (totalRead < buffer.Length)
                {
                    int read = await stream.ReadAsync(buffer.AsMemory(totalRead, 1), ct);
                    if (read == 0)
                    {
                        tcpClient.Close();
                        return;
                    }
                    totalRead += read;

                    if (totalRead >= 4 &&
                        buffer[totalRead - 4] == '\r' &&
                        buffer[totalRead - 3] == '\n' &&
                        buffer[totalRead - 2] == '\r' &&
                        buffer[totalRead - 1] == '\n')
                    {
                        break;
                    }
                }

                string headerText = Encoding.ASCII.GetString(buffer, 0, totalRead);
                var lines = headerText.Split("\r\n", StringSplitOptions.RemoveEmptyEntries);
                if (lines.Length == 0)
                {
                    tcpClient.Close();
                    return;
                }

                var requestLineParts = lines[0].Split(' ');
                if (requestLineParts.Length < 2 || requestLineParts[0] != "GET")
                {
                    await SendHttpErrorResponseAsync(stream, 400, "Bad Request", ct);
                    tcpClient.Close();
                    return;
                }

                string uriString = requestLineParts[1];
                int queryIdx = uriString.IndexOf('?');
                string query = queryIdx >= 0 ? uriString.Substring(queryIdx + 1) : string.Empty;
                string? pin = null;

                foreach (var pair in query.Split('&', StringSplitOptions.RemoveEmptyEntries))
                {
                    var kv = pair.Split('=', 2);
                    if (kv.Length == 2 && string.Equals(kv[0], "pin", StringComparison.OrdinalIgnoreCase))
                    {
                        pin = Uri.UnescapeDataString(kv[1]);
                        break;
                    }
                }

                if (string.IsNullOrWhiteSpace(pin) || pin != _pin)
                {
                    await SendHttpErrorResponseAsync(stream, 401, "Unauthorized - Invalid Pairing PIN", ct);
                    tcpClient.Close();
                    return;
                }

                string? secKey = null;
                bool isUpgrade = false;

                for (int i = 1; i < lines.Length; i++)
                {
                    int colonIdx = lines[i].IndexOf(':');
                    if (colonIdx > 0)
                    {
                        string headerName = lines[i].Substring(0, colonIdx).Trim();
                        string headerValue = lines[i].Substring(colonIdx + 1).Trim();

                        if (string.Equals(headerName, "Sec-WebSocket-Key", StringComparison.OrdinalIgnoreCase))
                        {
                            secKey = headerValue;
                        }
                        else if (string.Equals(headerName, "Upgrade", StringComparison.OrdinalIgnoreCase) &&
                                 string.Equals(headerValue, "websocket", StringComparison.OrdinalIgnoreCase))
                        {
                            isUpgrade = true;
                        }
                    }
                }

                if (!isUpgrade || string.IsNullOrEmpty(secKey))
                {
                    await SendHttpErrorResponseAsync(stream, 400, "Bad Request - Not a WebSocket Upgrade", ct);
                    tcpClient.Close();
                    return;
                }

                // WebSocket handshake response
                string acceptHash = Convert.ToBase64String(SHA1.HashData(Encoding.UTF8.GetBytes(secKey + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")));
                string response = "HTTP/1.1 101 Switching Protocols\r\n" +
                                  "Upgrade: websocket\r\n" +
                                  "Connection: Upgrade\r\n" +
                                  $"Sec-WebSocket-Accept: {acceptHash}\r\n\r\n";
                byte[] responseBytes = Encoding.ASCII.GetBytes(response);
                await stream.WriteAsync(responseBytes, ct);

                var webSocket = WebSocket.CreateFromStream(stream, isServer: true, subProtocol: null, keepAliveInterval: TimeSpan.FromSeconds(30));
                var client = new ClientSession(webSocket, tcpClient);
                _clients[client.Id] = client;
                OnClientsChanged?.Invoke();

                // Send immediate snapshot upon authentication
                var battery = _eventBridge.GetBatterySnapshot();
                var volume = _eventBridge.GetVolumeSnapshot();
                var media = _eventBridge.GetMediaSnapshot();
                await SendJsonAsync(client, battery, ct);
                await SendJsonAsync(client, volume, ct);
                await SendJsonAsync(client, media, ct);

                _ = ReceiveClientMessagesAsync(client, ct);
            }
            catch
            {
                try
                {
                    if (stream != null)
                    {
                        await SendHttpErrorResponseAsync(stream, 500, "Internal Server Error", ct);
                    }
                }
                catch { }

                try { tcpClient.Close(); } catch { }
            }
        }

        private static async Task SendHttpErrorResponseAsync(Stream stream, int statusCode, string statusDescription, CancellationToken ct)
        {
            try
            {
                string response = $"HTTP/1.1 {statusCode} {statusDescription}\r\n" +
                                  "Content-Length: 0\r\n" +
                                  "Connection: close\r\n\r\n";
                byte[] bytes = Encoding.ASCII.GetBytes(response);
                await stream.WriteAsync(bytes, ct);
                await stream.FlushAsync(ct);
            }
            catch { }
        }

        private async Task ReceiveClientMessagesAsync(ClientSession client, CancellationToken ct)
        {
            var buffer = new byte[4096];

            try
            {
                while (!ct.IsCancellationRequested && client.Socket.State == WebSocketState.Open)
                {
                    var result = await client.Socket.ReceiveAsync(new ArraySegment<byte>(buffer), ct);
                    if (result.MessageType == WebSocketMessageType.Close)
                    {
                        await client.Socket.CloseAsync(WebSocketCloseStatus.NormalClosure, "Closing", ct);
                        break;
                    }

                    if (result.MessageType == WebSocketMessageType.Text)
                    {
                        string message = Encoding.UTF8.GetString(buffer, 0, result.Count);
                        HandleInboundMessage(client, message);
                    }
                }
            }
            catch
            {
                // Connection terminated
            }
            finally
            {
                _clients.TryRemove(client.Id, out _);
                client.Dispose();
                UpdateTelemetryLoop();
                OnClientsChanged?.Invoke();
            }
        }

        private void HandleInboundMessage(ClientSession client, string message)
        {
            try
            {
                using var doc = JsonDocument.Parse(message);
                var root = doc.RootElement;

                if (!root.TryGetProperty("type", out var typeProp)) return;
                string? type = typeProp.GetString();

                switch (type)
                {
                    case "mode":
                        if (root.TryGetProperty("value", out var modeProp))
                        {
                            string? newMode = modeProp.GetString();
                            if (newMode == "full" || newMode == "notif_only")
                            {
                                client.Mode = newMode;
                                UpdateTelemetryLoop();
                            }
                        }
                        break;

                    case "set_volume":
                        if (root.TryGetProperty("level", out var levelProp) && levelProp.TryGetInt32(out int level))
                        {
                            _eventBridge.SetVolume(level);
                        }
                        break;

                    case "set_mute":
                        if (root.TryGetProperty("muted", out var muteProp))
                        {
                            _eventBridge.SetMute(muteProp.GetBoolean());
                        }
                        break;

                    case "media_control":
                        if (root.TryGetProperty("action", out var actionProp))
                        {
                            string? action = actionProp.GetString();
                            if (!string.IsNullOrEmpty(action))
                            {
                                _ = _eventBridge.SendMediaControlAsync(action);
                            }
                        }
                        break;
                }
            }
            catch
            {
                // Ignore malformed client payload
            }
        }

        private void UpdateTelemetryLoop()
        {
            lock (_loopLock)
            {
                bool anyFullClient = false;
                foreach (var client in _clients.Values)
                {
                    if (client.Mode == "full" && client.Socket.State == WebSocketState.Open)
                    {
                        anyFullClient = true;
                        break;
                    }
                }

                if (anyFullClient && _telemetryCts == null)
                {
                    _telemetryCts = new CancellationTokenSource();
                    _ = RunTelemetryLoopAsync(_telemetryCts.Token);
                }
                else if (!anyFullClient && _telemetryCts != null)
                {
                    try { _telemetryCts.Cancel(); } catch { }
                    _telemetryCts.Dispose();
                    _telemetryCts = null;
                }
            }
        }

        private async Task RunTelemetryLoopAsync(CancellationToken ct)
        {
            using var timer = new PeriodicTimer(TimeSpan.FromSeconds(1));

            try
            {
                while (!ct.IsCancellationRequested && await timer.WaitForNextTickAsync(ct))
                {
                    var telemetry = _hardwareSampler.Sample();
                    await BroadcastToFullClientsAsync(telemetry, ct);
                }
            }
            catch (OperationCanceledException)
            {
                // Graceful cancellation of telemetry loop
            }
        }

        private async Task BroadcastToFullClientsAsync<T>(T payload, CancellationToken ct = default)
        {
            byte[] bytes = JsonSerializer.SerializeToUtf8Bytes(payload, _jsonOptions);
            var segment = new ArraySegment<byte>(bytes);

            foreach (var client in _clients.Values)
            {
                if (client.Mode == "full" && client.Socket.State == WebSocketState.Open)
                {
                    _ = SafeSendAsync(client, segment, ct);
                }
            }
        }

        public async Task BroadcastToAllClientsAsync<T>(T payload, CancellationToken ct = default)
        {
            byte[] bytes = JsonSerializer.SerializeToUtf8Bytes(payload, _jsonOptions);
            var segment = new ArraySegment<byte>(bytes);

            foreach (var client in _clients.Values)
            {
                if (client.Socket.State == WebSocketState.Open)
                {
                    _ = SafeSendAsync(client, segment, ct);
                }
            }
        }

        private static async Task SendJsonAsync<T>(ClientSession client, T payload, CancellationToken ct = default)
        {
            byte[] bytes = JsonSerializer.SerializeToUtf8Bytes(payload, _jsonOptions);
            await SafeSendAsync(client, new ArraySegment<byte>(bytes), ct);
        }

        private static async Task SafeSendAsync(ClientSession client, ArraySegment<byte> segment, CancellationToken ct)
        {
            try
            {
                await client.SendLock.WaitAsync(ct);
                try
                {
                    if (client.Socket.State == WebSocketState.Open)
                    {
                        await client.Socket.SendAsync(segment, WebSocketMessageType.Text, true, ct);
                    }
                }
                finally
                {
                    client.SendLock.Release();
                }
            }
            catch { }
        }

        private static string LoadOrCreatePin()
        {
            try
            {
                var localSettings = Windows.Storage.ApplicationData.Current.LocalSettings;
                if (localSettings.Values.TryGetValue("PairingPin", out var val) && val is string pinStr && pinStr.Length == 6)
                {
                    return pinStr;
                }
                string newPin = GenerateSixDigitPin();
                localSettings.Values["PairingPin"] = newPin;
                return newPin;
            }
            catch
            {
                string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "LaptopMonitor");
                Directory.CreateDirectory(dir);
                string filePath = Path.Combine(dir, "pin.txt");

                if (File.Exists(filePath))
                {
                    string pin = File.ReadAllText(filePath).Trim();
                    if (pin.Length == 6 && int.TryParse(pin, out _))
                    {
                        return pin;
                    }
                }

                string newPin = GenerateSixDigitPin();
                File.WriteAllText(filePath, newPin);
                return newPin;
            }
        }

        private static string GenerateSixDigitPin()
        {
            return RandomNumberGenerator.GetInt32(100000, 1000000).ToString();
        }

        public void Dispose()
        {
            if (_disposed) return;
            _disposed = true;

            try { _serverCts?.Cancel(); } catch { }
            try { _telemetryCts?.Cancel(); } catch { }

            _telemetryCts?.Dispose();
            _serverCts?.Dispose();

            try { _mdnsAdvertiser?.Dispose(); } catch { }

            foreach (var client in _clients.Values)
            {
                client.Dispose();
            }
            _clients.Clear();

            try { _tcpListener?.Stop(); } catch { }
        }
    }
}
