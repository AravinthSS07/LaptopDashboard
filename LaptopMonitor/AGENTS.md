# Repository Guardrails — LaptopMonitor

## Strict Dependency Whitelist
- `LaptopMonitor.Agent.csproj` may ONLY reference:
  1. `System.Diagnostics.PerformanceCounter`
  2. `NAudio.Wasapi`
  3. `Haukcode.Mdns`
- DO NOT run `dotnet add package` for any other library.
- DO NOT install kernel-mode hardware monitoring libraries (`LibreHardwareMonitorLib`, `OpenHardwareMonitor`, `WinRing0`) or third-party JSON/WebSocket/logging packages.

## Architectural Constraints
- Headless WinForms tray app (`OutputType=WinExe`, `UseWindowsForms=true`) — no `Form` windows, no WPF, no WinUI.
- Target `net8.0-windows10.0.22621.0` (or `net9.0-windows10.0.22621.0`) so WinRT APIs (`Windows.Devices.Power.Battery`, `UserNotificationListener`) resolve natively.
- Keep idle CPU near 0%: never poll hardware counters unless at least one authenticated WebSocket client has requested `"mode": "full"`.
- Preserve existing Visual Studio solution linkage between `LaptopMonitor.Agent` and `LaptopMonitor.Package` (`.wapproj`).

## Version Control & Git Workflow
- Ensure a `.gitignore` excluding Visual Studio, .NET, and MSIX build outputs (`bin/`, `obj/`, `.vs/`, `*.user`, `AppPackages/`, `BundleArtifacts/`, `*.pfx`) is committed before staging code.
- Create dedicated branches for every new feature or bug fix using `feat/<short-name>` or `fix/<short-name>` instead of working directly on `main`.
- Verify `dotnet build LaptopMonitor.Agent/LaptopMonitor.Agent.csproj` passes with zero errors before creating a commit.
- Make an atomic commit using Conventional Commits (`feat:`, `fix:`, `chore:`) and run `git push -u origin <branch-name>` after completing each feature or bug fix.
- Never force-push (`git push --force`) or commit local pairing PINs or test certificates.