using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text.Json.Serialization;

namespace LaptopMonitor.Agent
{
    public record TelemetryPacket(
        [property: JsonPropertyName("type")] string Type,
        [property: JsonPropertyName("cpu")] double? Cpu,
        [property: JsonPropertyName("cpuTemp")] double? CpuTemp,
        [property: JsonPropertyName("ram")] double? Ram,
        [property: JsonPropertyName("disk")] double? Disk,
        [property: JsonPropertyName("gpu")] int? Gpu,
        [property: JsonPropertyName("gpuTemp")] int? GpuTemp
    );

    public sealed class HardwareSampler : IDisposable
    {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
        private struct MEMORYSTATUSEX
        {
            public uint dwLength;
            public uint dwMemoryLoad;
            public ulong ullTotalPhys;
            public ulong ullAvailPhys;
            public ulong ullTotalPageFile;
            public ulong ullAvailPageFile;
            public ulong ullTotalVirtual;
            public ulong ullAvailVirtual;
            public ulong ullAvailExtendedVirtual;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX lpBuffer);

        private PerformanceCounter? _cpuCounter;
        private PerformanceCounter? _ramCounter;
        private PerformanceCounter? _diskCounter;
        private PerformanceCounter? _cpuTempCounter;
        private readonly double _totalMemoryMb;
        private bool _disposed;

        public HardwareSampler()
        {
            // Total memory initialization
            var memStatus = new MEMORYSTATUSEX { dwLength = (uint)Marshal.SizeOf<MEMORYSTATUSEX>() };
            if (GlobalMemoryStatusEx(ref memStatus) && memStatus.ullTotalPhys > 0)
            {
                _totalMemoryMb = memStatus.ullTotalPhys / (1024.0 * 1024.0);
            }
            else
            {
                _totalMemoryMb = (double)GC.GetGCMemoryInfo().TotalAvailableMemoryBytes / (1024.0 * 1024.0);
            }

            InitCounters();
        }

        private void InitCounters()
        {
            try
            {
                if (PerformanceCounterCategory.Exists("Processor Information"))
                {
                    _cpuCounter = new PerformanceCounter("Processor Information", "% Processor Utility", "_Total");
                    _ = _cpuCounter.NextValue(); // Prime first read
                }
            }
            catch
            {
                try
                {
                    if (PerformanceCounterCategory.Exists("Processor"))
                    {
                        _cpuCounter = new PerformanceCounter("Processor", "% Processor Time", "_Total");
                        _ = _cpuCounter.NextValue();
                    }
                }
                catch { _cpuCounter = null; }
            }

            try
            {
                if (PerformanceCounterCategory.Exists("Memory"))
                {
                    _ramCounter = new PerformanceCounter("Memory", "Available MBytes");
                    _ = _ramCounter.NextValue();
                }
            }
            catch { _ramCounter = null; }

            try
            {
                if (PerformanceCounterCategory.Exists("PhysicalDisk"))
                {
                    _diskCounter = new PerformanceCounter("PhysicalDisk", "% Disk Time", "_Total");
                    _ = _diskCounter.NextValue();
                }
            }
            catch { _diskCounter = null; }

            try
            {
                if (PerformanceCounterCategory.Exists("Thermal Zone Information"))
                {
                    var cat = new PerformanceCounterCategory("Thermal Zone Information");
                    var instances = cat.GetInstanceNames();
                    if (instances.Length > 0)
                    {
                        _cpuTempCounter = new PerformanceCounter("Thermal Zone Information", "Temperature", instances[0]);
                        _ = _cpuTempCounter.NextValue();
                    }
                }
            }
            catch { _cpuTempCounter = null; }
        }

        /// <summary>
        /// Reads all hardware metrics on demand. Only called when full telemetry streaming is active.
        /// </summary>
        public TelemetryPacket Sample()
        {
            if (_disposed)
            {
                return new TelemetryPacket("telemetry", null, null, null, null, null, null);
            }

            double? cpu = null;
            if (_cpuCounter != null)
            {
                try
                {
                    float raw = _cpuCounter.NextValue();
                    cpu = Math.Round(Math.Clamp((double)raw, 0.0, 100.0), 1);
                }
                catch { }
            }

            double? ram = null;
            if (_ramCounter != null && _totalMemoryMb > 0)
            {
                try
                {
                    float availMb = _ramCounter.NextValue();
                    double usedMb = Math.Max(0.0, _totalMemoryMb - availMb);
                    ram = Math.Round(Math.Clamp((usedMb / _totalMemoryMb) * 100.0, 0.0, 100.0), 1);
                }
                catch { }
            }

            double? disk = null;
            if (_diskCounter != null)
            {
                try
                {
                    float raw = _diskCounter.NextValue();
                    disk = Math.Round(Math.Clamp((double)raw, 0.0, 100.0), 1);
                }
                catch { }
            }

            double? cpuTemp = null;
            if (_cpuTempCounter != null)
            {
                try
                {
                    float raw = _cpuTempCounter.NextValue();
                    // ACPI Thermal Zone returns tenths of Kelvin (e.g. 3000 = 300.0 K) or Kelvin
                    if (raw > 2000)
                    {
                        cpuTemp = Math.Round((raw - 2732.0) / 10.0, 1);
                    }
                    else if (raw > 200)
                    {
                        cpuTemp = Math.Round(raw - 273.15, 1);
                    }
                }
                catch { }
            }

            int? gpu = null;
            int? gpuTemp = null;
            var gpuMetrics = NvmlReader.Instance.GetMetrics();
            if (gpuMetrics.HasValue)
            {
                gpu = gpuMetrics.Value.Gpu;
                gpuTemp = gpuMetrics.Value.GpuTemp;
            }

            return new TelemetryPacket("telemetry", cpu, cpuTemp, ram, disk, gpu, gpuTemp);
        }

        public void Dispose()
        {
            if (_disposed) return;
            _disposed = true;

            _cpuCounter?.Dispose();
            _ramCounter?.Dispose();
            _diskCounter?.Dispose();
            _cpuTempCounter?.Dispose();
            NvmlReader.Instance.Dispose();
        }
    }
}
