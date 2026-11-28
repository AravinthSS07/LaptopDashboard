# LaptopDashboard 💻📱

> An ultra-low-overhead, real-time companion dashboard for your laptop. Turn your Android phone or tablet into an intelligent second screen for live hardware telemetry, media playback controls, notification mirroring, and system audio.

[![.NET 8](https://img.shields.io/badge/.NET-8.0-512BD4?logo=dotnet&logoColor=white)](https://dotnet.microsoft.com/)
[![Flutter 3](https://img.shields.io/badge/Flutter-3.24+-02569B?logo=flutter&logoColor=white)](https://flutter.dev/)
[![Platform](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)](https://www.microsoft.com/windows)
[![Android](https://img.shields.io/badge/Android-9.0+-3DDC84?logo=android&logoColor=white)](https://www.android.com/)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

---

## 🌟 Key Features

### 🖥️ Windows Tray Agent (`LaptopMonitor.Agent`)
- **Near-Zero Idle Overhead**: Implements Windows EcoQoS / Efficiency Mode. Hardware counters are strictly sampled **only** when an active companion is connected and requests `"mode": "full"`.
- **Hardware Telemetry Engine**:
  - **CPU**: Real-time total processor utility and thermal data.
  - **GPU**: Direct native NVML (`nvml.dll`) integration for NVIDIA GPU core utilization, VRAM usage, and temperatures.
  - **Memory**: High-precision physical RAM consumption via `GlobalMemoryStatusEx`.
  - **Disk**: Total physical storage drive activity time.
- **Audio & Battery Bridge**:
  - Real-time Master Volume & Mute listener via `NAudio.Wasapi`.
  - Real-time Laptop Battery charge percentage and power state via WinRT `Windows.Devices.Power.Battery`.
- **System Notification Mirroring**: Instant generic toast capture using WinRT `UserNotificationListener`.
- **Live Windows Media Controls**:
  - Listens to active media playback (Spotify, Chrome/YouTube, Apple Music, VLC) via `GlobalSystemMediaTransportControlsSessionManager`.
  - Remote playback controls: **Previous**, **Play/Pause**, and **Next**.
- **Unprivileged Dual-Stack LAN Server**:
  - Built-in `TcpListener` binding `0.0.0.0` and `::` across ports `8765-8770`.
  - No Administrator elevation or URL ACL registration required.
  - Instant Zeroconf/mDNS service broadcasting (`_laptopmon._tcp`) via `Haukcode.Mdns`.
  - Secure 6-digit PIN pairing.

### 📱 Android Companion App (`androidapp`)
- **Material 3 Tonal Design**: Sleek dark UI with Stitch design tokens, high-contrast accents, and tabular typography to prevent horizontal jitter.
- **Adaptive Layouts**:
  - **Portrait Mode**: Zero-scroll compact layout on standard phones with smooth fallback to `SingleChildScrollView` on compact or split-screen displays.
  - **Landscape Mode**: 3-column desk dock layout (Telemetry Grid | Battery & Notifications | Media & Volume Hub).
- **Live Media Card**: Clean title display with responsive transport buttons and volume stepper pill.
- **Screen Stay-Awake**: Keeps the mobile screen on while connected to your laptop, and releases the wake flag when disconnected to preserve battery.
- **Auto-Discovery & Pairing**: Discovers Windows agents over local Wi-Fi with one-tap PIN pairing and manual IP fallback.

---

## 🏗️ Architecture

```mermaid
flowchart TD
    subgraph Windows["Windows Host (LaptopMonitor.Agent)"]
        Tray["TrayApplicationContext (WinForms / NotifyIcon)"]
        Server["LanServer (TcpListener + Native WebSockets)"]
        Bridge["EventBridge (Wasapi + Battery + Notifs + WinRT Media)"]
        Sampler["HardwareSampler (PerfCounters + NVML)"]
        Mdns["MdnsAdvertiser (Haukcode.Mdns)"]

        Tray --> Server
        Server --> Bridge
        Server --> Sampler
        Server --> Mdns
    end

    subgraph Android["Android Companion (Flutter)"]
        Bonsoir["BonsoirDiscoveryService (mDNS)"]
        WSClient["WebSocketClientService (WebSockets)"]
        AppState["AppState (State Management)"]
        Screen["ScreenService (FLAG_KEEP_SCREEN_ON)"]
        UI["Responsive UI (Portrait / Landscape Desk Dock)"]

        Bonsoir --> AppState
        WSClient --> AppState
        AppState --> Screen
        AppState --> UI
    end

    Mdns -.->|"mDNS Service Broadcast"| Bonsoir
    WSClient <-->|"WebSocket JSON (Port 8765-8770)"| Server
```

---

## 📡 WebSocket Protocol

Communication between the Windows Agent and the Android App occurs over an authenticated WebSocket connection on ports `8765-8770`.

### Handshake & Authentication
```
ws://<laptop-ip>:<port>/?pin=<6-digit-pin>
```
- If the PIN is missing or invalid, the server immediately returns `HTTP 401 Unauthorized` and closes the connection.

### Inbound Server Packets (Laptop ➔ Mobile)
| Packet Type | Description | Example Payload |
|---|---|---|
| `telemetry` | 1-second interval hardware metrics | `{"type":"telemetry","cpu":14.2,"ram":42.5,"gpu":18,"gpuTemp":54,"disk":2.1}` |
| `battery` | Battery percentage & charging status | `{"type":"battery","percent":94,"status":"Charging"}` |
| `volume` | Master system volume & mute state | `{"type":"volume","level":50,"muted":false}` |
| `notification` | Mirrored Windows toast notification | `{"type":"notification","id":1024,"app":"Slack","title":"Alice","body":"Hi there!"}` |
| `media` | Currently playing media title & state | `{"type":"media","title":"Song Title","isPlaying":true}` |

### Outbound Client Packets (Mobile ➔ Laptop)
| Packet Type | Description | Example Payload |
|---|---|---|
| `mode` | Request telemetry mode (`full` or `notif_only`) | `{"type":"mode","value":"full"}` |
| `set_volume` | Adjust Windows master volume (0-100) | `{"type":"set_volume","level":65}` |
| `set_mute` | Toggle master mute state | `{"type":"set_mute","muted":true}` |
| `media_control` | Trigger media transport action | `{"type":"media_control","action":"play_pause"}` |

---

## 🚀 Getting Started

### Prerequisites
- **Windows Host**:
  - Windows 10 (Build 19041+) or Windows 11.
  - [.NET 8.0 SDK](https://dotnet.microsoft.com/download/dotnet/8.0).
- **Android Device / Emulator**:
  - Android 9.0+ (API 28+).
  - [Flutter SDK 3.24+](https://flutter.dev/docs/get-started/install).

---

### 1. Running the Windows Agent

1. Clone the repository:
   ```bash
   git clone https://github.com/AravinthSS07/LaptopDashboard.git
   cd LaptopDashboard
   ```
2. Build and launch the agent:
   ```powershell
   dotnet run --project LaptopMonitor/LaptopMonitor.Agent/LaptopMonitor.Agent.csproj
   ```
3. A tray icon will appear in your Windows taskbar.
   - Right-click the tray icon to view the **Port** and copy the **6-digit Security PIN**.

---

### 2. Running the Android Companion App

1. Connect your Android phone to the same Wi-Fi network as your laptop.
2. Navigate to the `androidapp` directory:
   ```bash
   cd androidapp
   ```
3. Fetch dependencies and run:
   ```bash
   flutter pub get
   flutter run
   ```
4. On the pairing sheet:
   - Your laptop will be automatically detected under **Discovered Windows Agents**.
   - Enter the 6-digit PIN from your laptop's tray icon.
   - Tap **Pair** to connect!
   - *(Optional)* If your network blocks multicast, expand **Manual Host Configuration**, enter the laptop's IP address, port, and PIN, and tap **Connect Manually**.

---

## 📁 Repository Structure

```
LaptopDashboard/
├── LaptopMonitor/
│   ├── LaptopMonitor.Agent/        # C# / .NET 8 headless WinForms tray agent
│   │   ├── EfficiencyMode.cs       # Windows EcoQoS process throttling
│   │   ├── EventBridge.cs          # Wasapi volume, WinRT battery, notifs & media
│   │   ├── HardwareSampler.cs      # Performance counters & memory sampler
│   │   ├── LanServer.cs            # Dual-stack TCP WebSocket server & mDNS advertiser
│   │   ├── NvmlReader.cs           # NVIDIA NVML GPU telemetry reader
│   │   ├── Program.cs              # Application entrypoint
│   │   └── TrayApplicationContext.cs # Taskbar tray menu & lifecycle
│   ├── LaptopMonitor.Package/      # MSIX packaging project (.wapproj)
│   ├── LaptopMonitor.slnx          # Visual Studio solution
│   └── AGENTS.md                   # Strict dependency & architecture guardrails
│
├── androidapp/                     # Flutter Android companion app
│   ├── android/                    # Android host project & native screen wakelock
│   ├── lib/
│   │   ├── models/                 # Data models (telemetry, battery, volume, media, notifs)
│   │   ├── services/               # Services (WebSockets, mDNS, battery, screen wakelock)
│   │   ├── state/                  # AppState ChangeNotifier
│   │   ├── theme/                  # Material 3 Tonal design tokens
│   │   └── ui/
│   │       ├── layouts/            # Responsive Portrait & Landscape layouts
│   │       └── widgets/            # TelemetryGrid, Cards, PairingSheet, Ribbon
│   └── test/                       # Flutter widget & unit test suite
│
└── README.md                       # Project documentation
```

---

## 🛡️ Repository Guardrails

The project strictly follows architectural guardrails documented in [AGENTS.md](file:///D:/Programming%20Projects/C%23/LaptopDash/LaptopMonitor/AGENTS.md):
- **C# Dependency Whitelist**: `LaptopMonitor.Agent` references only `System.Diagnostics.PerformanceCounter`, `NAudio.Wasapi`, and `Haukcode.Mdns`. No external websocket or JSON packages are permitted.
- **Headless WinForms**: `OutputType=WinExe` with zero forms/windows to ensure true zero idle resource consumption.
- **Target Framework**: Targets `net8.0-windows10.0.22621.0` so WinRT APIs (`Windows.Devices.Power`, `UserNotificationListener`, `GlobalSystemMediaTransportControlsSessionManager`) resolve natively.

---

## 📄 License
This project is open-source under the [MIT License](LICENSE).
