# Quick Start Guide

Get up and running with remote debugging on AKS Windows containers in minutes.

## Prerequisites

- Windows 10/11 with Docker Desktop (Windows containers enabled)
- Visual Studio 2022 or VS Code
- Azure subscription
- Azure CLI and kubectl installed

## 5-Minute Setup

### 1. Build the Application

```powershell
cd c:\Projects\dotnet-debugger
nuget restore NetFrameworkAKS.sln
msbuild NetFrameworkAKS.sln /p:Configuration=Release /p:DebugType=full
```

### 2. Build Docker Image

```powershell
# For local testing
docker build -f Dockerfile.debug -t netframework-aks:debug .

# Or use the script
.\scripts\build-docker-images.ps1 -ImageType debug
```

### 3. Deploy to AKS

```powershell
# One command deployment
.\scripts\deploy-to-aks.ps1 -AcrName <your-acr> -ResourceGroup <your-rg>
```

### 4. Start Debugging

```powershell
# Setup port forwarding
.\scripts\setup-port-forward.ps1

# In another terminal or Visual Studio:
# Debug > Attach to Process
# Connection target: localhost:4024
# Process: w3wp.exe
```

### 5. Test the Application

Open browser: `http://localhost:8080`

Set a breakpoint in `Controllers\HomeController.cs` and navigate to:
`http://localhost:8080/Home/TestBreakpoint?value=test`

## What's Included

- ✅ **Sample ASP.NET MVC app** with diagnostic endpoints
- ✅ **Docker images** (debug with remote tools + production)
- ✅ **Kubernetes manifests** for AKS deployment
- ✅ **PowerShell scripts** for automation
- ✅ **VS Code configuration** with launch tasks
- ✅ **Comprehensive documentation** covering all debugging scenarios

## Troubleshooting

### "Cannot connect to remote debugger"

```powershell
# Verify pod is running
kubectl get pods -n netframework-debug

# Check if remote debugger is running
kubectl exec -n netframework-debug <pod-name> -- powershell "Get-Process msvsmon"

# Restart port forwarding
.\scripts\setup-port-forward.ps1
```

### "Breakpoint will not currently be hit"

- Ensure PDB files exist in `src\NetFrameworkAKS\bin\Release\`
- Rebuild with: `msbuild /p:Configuration=Release /p:DebugType=full`
- Add symbol path in Visual Studio: Tools > Options > Debugging > Symbols

## Next Steps

- Read the full [README.md](README.md) for detailed instructions
- Review the [Remote Debugging Checklist](README.md#remote-debugging-checklist)
- Learn about ["Frame not in module" issues](README.md#frame-not-in-module)

## Support

For detailed troubleshooting, see the [Troubleshooting section](README.md#troubleshooting) in README.md.
