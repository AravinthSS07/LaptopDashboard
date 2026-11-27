using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json.Serialization;
using System.Threading.Tasks;
using NAudio.CoreAudioApi;
using Windows.Devices.Power;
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

    public sealed class EventBridge : IDisposable
    {
        public event Action<BatteryPacket>? OnBatteryChanged;
        public event Action<VolumePacket>? OnVolumeChanged;
        public event Action<NotificationPacket>? OnNotificationReceived;

        private MMDeviceEnumerator? _deviceEnumerator;
        private MMDevice? _audioDevice;
        private UserNotificationListener? _notificationListener;
        private bool _disposed;

        public EventBridge()
        {
            InitAudio();
            InitBattery();
            _ = InitNotificationsAsync();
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

            _audioDevice?.Dispose();
            _deviceEnumerator?.Dispose();
        }
    }
}
