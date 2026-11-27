using System;
using System.Windows.Forms;

namespace LaptopMonitor.Agent
{
    internal static class Program
    {
        [STAThread]
        static void Main()
        {
            EfficiencyMode.Enable();
            ApplicationConfiguration.Initialize();
            Application.Run(new TrayApplicationContext());
        }
    }
}
