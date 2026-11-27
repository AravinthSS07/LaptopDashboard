using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json.Serialization;
using System.Threading.Tasks;
using NAudio.CoreAudioApi;
using Windows.Devices.Power;
using Windows.Media.Control;
using Windows.System.Power;
using Windows.UI.Notifications;
using Windows.UI.Notifications.Management;

namespace LaptopMonitor.Agent
{
    public record BatteryPacket(
        [property: JsonPropertyName("type")] string Type,
        [property: JsonPropertyName("percent")] int? Percent,
        [property: JsonPropertyName("status")] string Status
    );

    public record VolumePacket(
        [property: JsonPropertyName("type")] string Type,
        [property: JsonPropertyName("level")] int Level,
        [property: JsonPropertyName("muted")] bool Muted
    );

    public record NotificationPacket(
        [property: JsonPropertyName("type")] string Type,
        [property: JsonPropertyName("id")] uint Id,
        [property: JsonPropertyName("app")] string App,
        [property: JsonPropertyName("title")] string Title,
        [property: JsonPropertyName("body")] string Body
    );

    public record MediaPacket(
        [property: JsonPropertyName("type")] string Type,
        [property: JsonPropertyName("title")] string Title,
        [property: JsonPropertyName("isPlaying")] bool IsPlaying
    );

    public sealed class EventBridge : IDisposable
    {
        public event Action<BatteryPacket>? OnBatteryChanged;
        public event Action<VolumePacket>? OnVolumeChanged;
        public event Action<NotificationPacket>? OnNotificationReceived;
        public event Action<MediaPacket>? OnMediaChanged;

        private MMDeviceEnumerator? _deviceEnumerator;
        private MMDevice? _audioDevice;
        private UserNotificationListener? _notificationListener;
        private GlobalSystemMediaTransportControlsSessionManager? _mediaManager;
        private GlobalSystemMediaTransportControlsSession? _currentSession;
        private string _currentTitle = string.Empty;
        private bool _currentIsPlaying = false;
        private bool _disposed;

        public EventBridge()
        {
            InitAudio();
            InitBattery();
            _ = InitNotificationsAsync();
            _ = InitMediaAsync();
        }

        private void InitAudio()
        {
            try
            {
                _deviceEnumerator = new MMDeviceEnumerator();
                _audioDevice = _deviceEnumerator.GetDefaultAudioEndpoint(DataFlow.Render, Role.Multimedia);
                if (_audioDevice?.AudioEndpointVolume != null)
                {
                    _audioDevice.AudioEndpointVolume.OnVolumeNotification += OnAudioVolumeNotification;
                }
            }
            catch
            {
                // Graceful fallback if no audio render endpoint is available
            }
        }

        private void OnAudioVolumeNotification(AudioVolumeNotificationData data)
        {
            int level = (int)Math.Round(data.MasterVolume * 100);
            OnVolumeChanged?.Invoke(new VolumePacket("volume", level, data.Muted));
        }

        public VolumePacket GetVolumeSnapshot()
        {
            try
            {
                if (_audioDevice?.AudioEndpointVolume != null)
                {
                    int level = (int)Math.Round(_audioDevice.AudioEndpointVolume.MasterVolumeLevelScalar * 100);
                    bool muted = _audioDevice.AudioEndpointVolume.Mute;
                    return new VolumePacket("volume", level, muted);
                }
            }
            catch { }

            return new VolumePacket("volume", 0, false);
        }

        public void SetVolume(int percent)
        {
            try
            {
                if (_audioDevice?.AudioEndpointVolume != null)
                {
                    float scalar = Math.Clamp(percent, 0, 100) / 100.0f;
                    _audioDevice.AudioEndpointVolume.MasterVolumeLevelScalar = scalar;
                }
            }
            catch { }
        }

        public void SetMute(bool muted)
        {
            try
            {
                if (_audioDevice?.AudioEndpointVolume != null)
                {
                    _audioDevice.AudioEndpointVolume.Mute = muted;
                }
            }
            catch { }
        }

        private void InitBattery()
        {
            try
            {
                Battery.AggregateBattery.ReportUpdated += OnBatteryReportUpdated;
            }
            catch { }
        }

        private void OnBatteryReportUpdated(Battery sender, object args)
        {
            var packet = GetBatterySnapshot();
            OnBatteryChanged?.Invoke(packet);
        }

        public BatteryPacket GetBatterySnapshot()
        {
            try
            {
                var report = Battery.AggregateBattery.GetReport();
                int? full = report.FullChargeCapacityInMilliwattHours;
                int? remaining = report.RemainingCapacityInMilliwattHours;
                int? percent = null;

                if (full.HasValue && full.Value > 0 && remaining.HasValue)
                {
                    percent = (int)Math.Round(Math.Clamp((remaining.Value * 100.0) / full.Value, 0.0, 100.0));
                }

                string status = report.Status switch
                {
                    BatteryStatus.Charging => "Charging",
                    BatteryStatus.Discharging => "Discharging",
                    BatteryStatus.Idle => "Idle",
                    BatteryStatus.NotPresent => "NotPresent",
                    _ => report.Status.ToString()
                };

                return new BatteryPacket("battery", percent, status);
            }
            catch
            {
                return new BatteryPacket("battery", null, "NotPresent");
            }
        }

        private async Task InitNotificationsAsync()
        {
            try
            {
                _notificationListener = UserNotificationListener.Current;
                if (_notificationListener == null) return;

                var access = await _notificationListener.RequestAccessAsync();
                if (access == UserNotificationListenerAccessStatus.Allowed)
                {
                    _notificationListener.NotificationChanged += OnNotificationChanged;
                }
            }
            catch
            {
                // In unpackaged execution or when permission is not granted, listener will be inactive
            }
        }

        private void OnNotificationChanged(UserNotificationListener sender, UserNotificationChangedEventArgs args)
        {
            if (args.ChangeKind != UserNotificationChangedKind.Added) return;

            try
            {
                var notif = sender.GetNotification(args.UserNotificationId);
                if (notif == null) return;

                string appName = notif.AppInfo?.DisplayInfo?.DisplayName ?? "Windows";
                string title = string.Empty;
                string body = string.Empty;

                var binding = notif.Notification?.Visual?.GetBinding(KnownNotificationBindings.ToastGeneric);
                if (binding != null)
                {
                    var textElements = binding.GetTextElements().ToList();
                    if (textElements.Count > 0)
                    {
                        title = textElements[0].Text ?? string.Empty;
                    }
                    if (textElements.Count > 1)
                    {
                        body = string.Join(" ", textElements.Skip(1).Select(e => e.Text ?? string.Empty)).Trim();
                    }
                }

                OnNotificationReceived?.Invoke(new NotificationPacket("notification", notif.Id, appName, title, body));
            }
            catch { }
        }

        private async Task InitMediaAsync()
        {
            try
            {
                _mediaManager = await GlobalSystemMediaTransportControlsSessionManager.RequestAsync();
                if (_mediaManager != null)
                {
                    _mediaManager.CurrentSessionChanged += OnMediaCurrentSessionChanged;
                    await RefreshMediaSessionAsync();
                }
            }
            catch { }
        }

        private void OnMediaCurrentSessionChanged(GlobalSystemMediaTransportControlsSessionManager sender, CurrentSessionChangedEventArgs args)
        {
            _ = RefreshMediaSessionAsync();
        }

        private async Task RefreshMediaSessionAsync()
        {
            try
            {
                if (_currentSession != null)
                {
                    _currentSession.MediaPropertiesChanged -= OnMediaPropertiesChanged;
                    _currentSession.PlaybackInfoChanged -= OnPlaybackInfoChanged;
                }

                _currentSession = _mediaManager?.GetCurrentSession();
                if (_currentSession != null)
                {
                    _currentSession.MediaPropertiesChanged += OnMediaPropertiesChanged;
                    _currentSession.PlaybackInfoChanged += OnPlaybackInfoChanged;
                    await UpdateMediaStateAsync();
                }
                else
                {
                    _currentTitle = string.Empty;
                    _currentIsPlaying = false;
                    OnMediaChanged?.Invoke(new MediaPacket("media", string.Empty, false));
                }
            }
            catch { }
        }

        private void OnMediaPropertiesChanged(GlobalSystemMediaTransportControlsSession sender, MediaPropertiesChangedEventArgs args)
        {
            _ = UpdateMediaStateAsync();
        }

        private void OnPlaybackInfoChanged(GlobalSystemMediaTransportControlsSession sender, PlaybackInfoChangedEventArgs args)
        {
            _ = UpdateMediaStateAsync();
        }

        private async Task UpdateMediaStateAsync()
        {
            try
            {
                if (_currentSession == null) return;
                var props = await _currentSession.TryGetMediaPropertiesAsync();
                var playbackInfo = _currentSession.GetPlaybackInfo();

                _currentTitle = props?.Title ?? string.Empty;
                _currentIsPlaying = playbackInfo?.PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;

                OnMediaChanged?.Invoke(new MediaPacket("media", _currentTitle, _currentIsPlaying));
            }
            catch { }
        }

        public MediaPacket GetMediaSnapshot()
        {
            return new MediaPacket("media", _currentTitle, _currentIsPlaying);
        }

        public async Task SendMediaControlAsync(string action)
        {
            try
            {
                var session = _mediaManager?.GetCurrentSession();
                if (session == null) return;

                switch (action.ToLowerInvariant())
                {
                    case "play_pause":
                        await session.TryTogglePlayPauseAsync();
                        break;
                    case "next":
                        await session.TrySkipNextAsync();
                        break;
                    case "prev":
                        await session.TrySkipPreviousAsync();
                        break;
                }
            }
            catch { }
        }

        public void Dispose()
        {
            if (_disposed) return;
            _disposed = true;

            try
            {
                if (_audioDevice?.AudioEndpointVolume != null)
                {
                    _audioDevice.AudioEndpointVolume.OnVolumeNotification -= OnAudioVolumeNotification;
                }
            }
            catch { }

            try
            {
                Battery.AggregateBattery.ReportUpdated -= OnBatteryReportUpdated;
            }
            catch { }

            try
            {
                if (_notificationListener != null)
                {
                    _notificationListener.NotificationChanged -= OnNotificationChanged;
                }
            }
            catch { }

            try
            {
                if (_mediaManager != null)
                {
                    _mediaManager.CurrentSessionChanged -= OnMediaCurrentSessionChanged;
                }
                if (_currentSession != null)
                {
                    _currentSession.MediaPropertiesChanged -= OnMediaPropertiesChanged;
                    _currentSession.PlaybackInfoChanged -= OnPlaybackInfoChanged;
                }
            }
            catch { }

            _audioDevice?.Dispose();
            _deviceEnumerator?.Dispose();
        }
    }
}
