# Sample .NET Framework Application for AKS Windows Container Debugging

This repository contains a complete sample demonstrating how to deploy and remotely debug .NET Framework applications running in AKS Windows containers.

## 📖 Documentation

- **[QUICKSTART.md](QUICKSTART.md)** - Get started in 5 minutes
- **[README.md](README.md)** - Complete guide with all debugging scenarios

## 🎯 Key Features

1. **Remote Debugging Checklist** - Complete pre/post-deployment verification
2. **Step-by-Step Connection Guide** - Detailed instructions for connecting to AKS containers
3. **Visual Studio Integration** - Attach VS 2022 to Windows containers
4. **VS Code Integration** - Debug with VS Code using launch configurations
5. **"Frame not in module" Guide** - Understand and fix IIS debugging issues
6. **Recommended Configurations** - Best practices for successful debugging

## 🚀 Quick Links

| Task | Command |
|------|---------|
| Build solution | `msbuild NetFrameworkAKS.sln /p:Configuration=Release` |
| Build debug image | `.\scripts\build-docker-images.ps1 -ImageType debug` |
| Deploy to AKS | `.\scripts\deploy-to-aks.ps1 -AcrName <acr> -ResourceGroup <rg>` |
| Start port forwarding | `.\scripts\setup-port-forward.ps1` |
| Cleanup resources | `.\scripts\cleanup.ps1` |

## 📁 Project Structure

```
dotnet-debugger/
├── src/NetFrameworkAKS/          # ASP.NET MVC application
├── k8s/                           # Kubernetes manifests
├── scripts/                       # PowerShell automation scripts
├── Dockerfile.debug               # Debug image with VS Remote Tools
├── Dockerfile.production          # Production-optimized image
├── README.md                      # Complete documentation
└── QUICKSTART.md                  # 5-minute setup guide
```

## 🔍 What You'll Learn

- How to configure Visual Studio Remote Debugger in Windows containers
- kubectl port-forward for secure debugging access
- Attaching Visual Studio 2022 to IIS worker processes (w3wp.exe)
- Configuring VS Code for remote debugging
- Troubleshooting "Frame not in module" errors in containerized IIS
- Best practices for symbol files, source mapping, and build configurations
- Security considerations for debug vs production images

## 💻 Technologies

- .NET Framework 4.8
- ASP.NET MVC 5
- Windows Server 2022 containers
- Azure Kubernetes Service (AKS)
- Visual Studio Remote Debugger 2022
- IIS 10

## 📋 Prerequisites

- Windows 10/11 or Windows Server
- Visual Studio 2022 or VS Code
- Docker Desktop with Windows containers
- Azure subscription with AKS cluster
- kubectl and Azure CLI

## 🏁 Getting Started

```powershell
# Clone and build
cd c:\Projects\dotnet-debugger
nuget restore NetFrameworkAKS.sln
msbuild NetFrameworkAKS.sln /p:Configuration=Release /p:DebugType=full

# Deploy to AKS
.\scripts\deploy-to-aks.ps1 -AcrName <your-acr> -ResourceGroup <your-rg>

# Start debugging
.\scripts\setup-port-forward.ps1
# Then attach Visual Studio to localhost:4024
```

For detailed instructions, see [QUICKSTART.md](QUICKSTART.md) or [README.md](README.md).

## 🎓 Use Cases

This sample is perfect for:

- Learning remote debugging techniques for Windows containers
- Troubleshooting production issues in AKS
- Understanding containerized IIS debugging challenges
- Building debugging workflows for .NET Framework in Kubernetes
- Training teams on AKS Windows container operations

## 📝 License

This sample is provided for educational purposes.

## 🤝 Contributing

Contributions welcome! Please submit issues or PRs for:
- Additional debugging scenarios
- Performance improvements
- Documentation updates
- Bug fixes

---

**Ready to start debugging?** Check out [QUICKSTART.md](QUICKSTART.md) for a 5-minute setup guide.
