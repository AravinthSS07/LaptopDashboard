using System;
using System.IO;
using System.Runtime.InteropServices;

namespace LaptopMonitor.Agent
{
    public sealed class NvmlReader : IDisposable
    {
        private static readonly Lazy<NvmlReader> _instance = new(() => new NvmlReader());
        public static NvmlReader Instance => _instance.Value;

        [StructLayout(LayoutKind.Sequential)]
        public struct NvmlUtilization
        {
            public uint Gpu;
            public uint Memory;
        }

        public enum NvmlTemperatureSensors
        {
            Gpu = 0
        }

        public enum NvmlReturn
        {
            Success = 0
        }

        [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
        private delegate NvmlReturn nvmlInit_v2_t();

        [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
        private delegate NvmlReturn nvmlDeviceGetHandleByIndex_v2_t(uint index, out IntPtr device);

        [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
        private delegate NvmlReturn nvmlDeviceGetUtilizationRates_t(IntPtr device, out NvmlUtilization rates);

        [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
        private delegate NvmlReturn nvmlDeviceGetTemperature_t(IntPtr device, NvmlTemperatureSensors sensorType, out uint temp);

        [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
        private delegate NvmlReturn nvmlShutdown_t();

        private readonly IntPtr _dllHandle;
        private readonly nvmlInit_v2_t? _nvmlInit_v2;
        private readonly nvmlDeviceGetHandleByIndex_v2_t? _nvmlDeviceGetHandleByIndex_v2;
        private readonly nvmlDeviceGetUtilizationRates_t? _nvmlDeviceGetUtilizationRates;
        private readonly nvmlDeviceGetTemperature_t? _nvmlDeviceGetTemperature;
        private readonly nvmlShutdown_t? _nvmlShutdown;

        private IntPtr _deviceHandle = IntPtr.Zero;
        private bool _isInitialized;
        private bool _disposed;

        public bool IsAvailable => _isInitialized && _deviceHandle != IntPtr.Zero;

        private NvmlReader()
        {
            _dllHandle = TryLoadNvml();
            if (_dllHandle == IntPtr.Zero) return;

            _nvmlInit_v2 = GetExport<nvmlInit_v2_t>("nvmlInit_v2");
            _nvmlDeviceGetHandleByIndex_v2 = GetExport<nvmlDeviceGetHandleByIndex_v2_t>("nvmlDeviceGetHandleByIndex_v2");
            _nvmlDeviceGetUtilizationRates = GetExport<nvmlDeviceGetUtilizationRates_t>("nvmlDeviceGetUtilizationRates");
            _nvmlDeviceGetTemperature = GetExport<nvmlDeviceGetTemperature_t>("nvmlDeviceGetTemperature");
            _nvmlShutdown = GetExport<nvmlShutdown_t>("nvmlShutdown");

            if (_nvmlInit_v2 == null || _nvmlDeviceGetHandleByIndex_v2 == null ||
                _nvmlDeviceGetUtilizationRates == null || _nvmlDeviceGetTemperature == null)
            {
                return;
            }

            try
            {
                if (_nvmlInit_v2() == NvmlReturn.Success)
                {
                    _isInitialized = true;
                    if (_nvmlDeviceGetHandleByIndex_v2(0, out _deviceHandle) != NvmlReturn.Success)
                    {
                        _deviceHandle = IntPtr.Zero;
                    }
                }
            }
            catch
            {
                _isInitialized = false;
                _deviceHandle = IntPtr.Zero;
            }
        }

        private static IntPtr TryLoadNvml()
        {
            if (NativeLibrary.TryLoad("nvml.dll", out var handle))
                return handle;

            string programFiles = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
            string nvmlPath1 = Path.Combine(programFiles, "NVIDIA Corporation", "NVSMI", "nvml.dll");
            if (File.Exists(nvmlPath1) && NativeLibrary.TryLoad(nvmlPath1, out handle))
                return handle;

            string sys32 = Environment.GetFolderPath(Environment.SpecialFolder.System);
            string nvmlPath2 = Path.Combine(sys32, "nvml.dll");
            if (File.Exists(nvmlPath2) && NativeLibrary.TryLoad(nvmlPath2, out handle))
                return handle;

            return IntPtr.Zero;
        }

        private T? GetExport<T>(string name) where T : Delegate
        {
            if (_dllHandle == IntPtr.Zero) return null;
            if (NativeLibrary.TryGetExport(_dllHandle, name, out var address))
            {
                return Marshal.GetDelegateForFunctionPointer<T>(address);
            }
            return null;
        }

        public (int Gpu, int GpuTemp)? GetMetrics()
        {
            if (!IsAvailable || _disposed) return null;

            try
            {
                int? gpuUtil = null;
                int? gpuTemp = null;

                if (_nvmlDeviceGetUtilizationRates!(_deviceHandle, out var rates) == NvmlReturn.Success)
                {
                    gpuUtil = (int)rates.Gpu;
                }

                if (_nvmlDeviceGetTemperature!(_deviceHandle, NvmlTemperatureSensors.Gpu, out var temp) == NvmlReturn.Success)
                {
                    gpuTemp = (int)temp;
                }

                if (gpuUtil.HasValue || gpuTemp.HasValue)
                {
                    return (gpuUtil ?? 0, gpuTemp ?? 0);
                }
            }
            catch
            {
                // Silently return null on any communication or driver error
            }

            return null;
        }

        public void Dispose()
        {
            if (_disposed) return;
            _disposed = true;

            try
            {
                if (_isInitialized && _nvmlShutdown != null)
                {
                    _nvmlShutdown();
                }
            }
            catch { }

            if (_dllHandle != IntPtr.Zero)
            {
                try
                {
                    NativeLibrary.Free(_dllHandle);
                }
                catch { }
            }
        }
    }
}
