using System;
using System.Drawing;
using System.Threading;
using System.Windows.Forms;

namespace LaptopMonitor.Agent
{
    public sealed class TrayApplicationContext : ApplicationContext
    {
        private readonly SynchronizationContext? _syncContext;
        private readonly EventBridge _eventBridge;
        private readonly HardwareSampler _hardwareSampler;
        private readonly LanServer _lanServer;

        private readonly NotifyIcon _notifyIcon;
        private readonly ContextMenuStrip _contextMenu;
        private readonly ToolStripMenuItem _statusItem;
        private readonly ToolStripMenuItem _clientsItem;
        private readonly ToolStripMenuItem _pinItem;
        private readonly ToolStripMenuItem _copyPinItem;
        private readonly ToolStripMenuItem _exitItem;

        public TrayApplicationContext()
        {
            _syncContext = SynchronizationContext.Current;

            _eventBridge = new EventBridge();
            _hardwareSampler = new HardwareSampler();
            _lanServer = new LanServer(_eventBridge, _hardwareSampler);

            _contextMenu = new ContextMenuStrip();

            _statusItem = new ToolStripMenuItem("LaptopMonitor: Starting...") { Enabled = false };
            _clientsItem = new ToolStripMenuItem("Connected: 0") { Enabled = false };
            _pinItem = new ToolStripMenuItem($"PIN: {_lanServer.Pin}") { Enabled = false };
            _copyPinItem = new ToolStripMenuItem("Copy PIN", null, OnCopyPinClicked);
            _exitItem = new ToolStripMenuItem("Exit", null, OnExitClicked);

            _contextMenu.Items.Add(_statusItem);
            _contextMenu.Items.Add(_clientsItem);
            _contextMenu.Items.Add(_pinItem);
            _contextMenu.Items.Add(_copyPinItem);
            _contextMenu.Items.Add(new ToolStripSeparator());
            _contextMenu.Items.Add(_exitItem);

            _notifyIcon = new NotifyIcon
            {
                Icon = CreateTrayIcon(),
                ContextMenuStrip = _contextMenu,
                Text = "LaptopMonitor Agent",
                Visible = true
            };

            _lanServer.OnClientsChanged += OnLanServerClientsChanged;

            bool started = _lanServer.Start();
            if (started)
            {
                _statusItem.Text = $"Status: Running (Port {_lanServer.Port})";
                _notifyIcon.Text = $"LaptopMonitor Agent (Port {_lanServer.Port})";
            }
            else
            {
                _statusItem.Text = "Status: Failed to Bind Port";
                _notifyIcon.Text = "LaptopMonitor Agent (Bind Failed)";
            }
        }

        private void OnLanServerClientsChanged()
        {
            if (_syncContext != null)
            {
                _syncContext.Post(_ => UpdateClientsDisplay(), null);
            }
            else
            {
                UpdateClientsDisplay();
            }
        }

        private void UpdateClientsDisplay()
        {
            _clientsItem.Text = $"Connected: {_lanServer.ConnectedClientsCount}";
        }

        private void OnCopyPinClicked(object? sender, EventArgs e)
        {
            try
            {
                Clipboard.SetText(_lanServer.Pin);
            }
            catch { }
        }

        private void OnExitClicked(object? sender, EventArgs e)
        {
            ExitThread();
        }

        protected override void ExitThreadCore()
        {
            _lanServer.OnClientsChanged -= OnLanServerClientsChanged;

            _notifyIcon.Visible = false;
            _notifyIcon.Dispose();
            _contextMenu.Dispose();

            _lanServer.Dispose();
            _hardwareSampler.Dispose();
            _eventBridge.Dispose();

            base.ExitThreadCore();
        }

        private static Icon CreateTrayIcon()
        {
            try
            {
                using var bmp = new Bitmap(32, 32);
                using (var g = Graphics.FromImage(bmp))
                {
                    g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
                    g.Clear(Color.Transparent);

                    using var brush = new SolidBrush(Color.FromArgb(0, 122, 255));
                    using var pen = new Pen(Color.FromArgb(0, 122, 255), 2.5f);
                    using var darkBrush = new SolidBrush(Color.FromArgb(20, 20, 20));

                    // Outer monitor screen
                    g.DrawRectangle(pen, 4, 5, 24, 16);
                    // Stand base
                    g.DrawLine(pen, 16, 21, 16, 26);
                    g.DrawLine(pen, 10, 26, 22, 26);

                    // Activity dot inside screen
                    g.FillEllipse(brush, 13, 10, 6, 6);
                }

                return Icon.FromHandle(bmp.GetHicon());
            }
            catch
            {
                return SystemIcons.Application;
            }
        }
    }
}
