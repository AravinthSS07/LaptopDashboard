using System;
using System.Collections.Concurrent;
using System.IO;
using System.Net;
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

        private HttpListener? _httpListener;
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
            public string Mode { get; set; } = "notif_only";
            public SemaphoreSlim SendLock { get; } = new(1, 1);

            public ClientSession(WebSocket socket)
            {
                Socket = socket;
            }

            public void Dispose()
            {
                try { Socket.Dispose(); } catch { }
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

            if (_httpListener == null || _port == -1)
            {
                return false;
            }

            StartMdns();
            _ = AcceptConnectionsLoopAsync(_serverCts.Token);
            return true;
        }

        private bool TryStartListener(int port)
        {
            // 1. Try wildcard plus
            if (TryBindPrefix($"http://+:{port}/", port)) return true;

            // 2. Try wildcard star
            if (TryBindPrefix($"http://*:{port}/", port)) return true;

            // 3. Fallback to localhost and local IPs
            try
            {
                var listener = new HttpListener();
                listener.Prefixes.Add($"http://localhost:{port}/");
                listener.Prefixes.Add($"http://127.0.0.1:{port}/");
                listener.Start();
                _httpListener = listener;
                return true;
            }
            catch
            {
                return false;
            }
        }

        private bool TryBindPrefix(string prefix, int port)
        {
            try
            {
                var listener = new HttpListener();
                listener.Prefixes.Add(prefix);
                listener.Start();
                _httpListener = listener;
                return true;
            }
            catch
            {
                return false;
            }
        }

        private void StartMdns()
        {
            try
            {
                var profile = new ServiceProfile(Environment.MachineName, "_laptopmon._tcp", (ushort)_port);
                _mdnsAdvertiser = new MdnsAdvertiser(profile);
                _mdnsAdvertiser.Start();
            }
            catch
            {
                // Graceful fallback if mDNS cannot bind
            }
        }

        private async Task AcceptConnectionsLoopAsync(CancellationToken ct)
        {
            while (!ct.IsCancellationRequested && _httpListener != null && _httpListener.IsListening)
            {
                try
                {
                    var context = await _httpListener.GetContextAsync();
                    _ = ProcessHttpContextAsync(context, ct);
                }
                catch (HttpListenerException) when (ct.IsCancellationRequested)
                {
                    break;
                }
                catch (ObjectDisposedException)
                {
                    break;
                }
                catch
                {
                    // Continue accepting requests
                }
            }
        }

        private async Task ProcessHttpContextAsync(HttpListenerContext context, CancellationToken ct)
        {
            try
            {
                if (!context.Request.IsWebSocketRequest)
                {
                    context.Response.StatusCode = 400;
                    context.Response.Close();
                    return;
                }

                string? pin = context.Request.QueryString["pin"];
                if (string.IsNullOrWhiteSpace(pin) || pin != _pin)
                {
                    context.Response.StatusCode = 401;
                    context.Response.StatusDescription = "Unauthorized - Invalid Pairing PIN";
                    context.Response.Close();
                    return;
                }

                var wsContext = await context.AcceptWebSocketAsync(subProtocol: null);
                var client = new ClientSession(wsContext.WebSocket);
                _clients[client.Id] = client;
                OnClientsChanged?.Invoke();

                // Send immediate snapshot upon authentication
                var battery = _eventBridge.GetBatterySnapshot();
                var volume = _eventBridge.GetVolumeSnapshot();
                await SendJsonAsync(client, battery, ct);
                await SendJsonAsync(client, volume, ct);

                _ = ReceiveClientMessagesAsync(client, ct);
            }
            catch
            {
                try
                {
                    context.Response.StatusCode = 500;
                    context.Response.Close();
                }
                catch { }
            }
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

            try { _httpListener?.Stop(); } catch { }
            try { _httpListener?.Close(); } catch { }
        }
    }
}
