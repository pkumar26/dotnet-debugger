# .NET Framework on AKS Windows Containers - Remote Debugging Guide

Complete guide for deploying and debugging .NET Framework applications on Azure Kubernetes Service (AKS) with Windows containers.

## 📋 Table of Contents

1. [Prerequisites](#prerequisites)
2. [Quick Start](#quick-start)
3. [Remote Debugging Checklist for AKS Windows Containers](#remote-debugging-checklist)
4. [Step-by-Step: Connecting to AKS Containers](#step-by-step-guide)
5. [Attaching Visual Studio to Windows Containers](#attaching-visual-studio)
6. [Attaching Visual Studio Code to Windows Containers](#attaching-visual-studio-code)
7. [Understanding "Frame not in module" Behavior](#frame-not-in-module)
8. [Recommended Configurations](#recommended-configurations)
9. [Troubleshooting](#troubleshooting)

---

## Prerequisites

### Local Development Machine

- **Windows 10/11 or Windows Server 2019+**
- **Visual Studio 2022** (any edition) with:
  - ASP.NET and web development workload
  - .NET Framework 4.8 SDK
  - Remote Tools for Visual Studio 2022
- **OR Visual Studio Code** with:
  - C# extension
  - Docker extension
- **Docker Desktop** (with Windows container support enabled)
- **Azure CLI** (`az`) version 2.40+
- **kubectl** version 1.24+
- **PowerShell 7+** (recommended)

### Azure Resources

- **Azure subscription** with contributor access
- **Azure Container Registry (ACR)** for storing images
- **AKS cluster** with:
  - Windows node pool (Windows Server 2022)
  - At least Standard_D4s_v3 or larger VMs
  - Network policy support (optional but recommended)
  - Azure CNI networking (recommended)

### Verify Prerequisites

```powershell
# Check Azure CLI
az --version

# Check kubectl
kubectl version --client

# Check Docker
docker version

# Verify Windows container support
docker run --rm mcr.microsoft.com/windows/nanoserver:ltsc2022 cmd /c echo "Windows containers working"
```

---

## Quick Start

```powershell
# 1. Clone or download this repository
cd c:\Projects\dotnet-debugger

# 2. Restore NuGet packages
nuget restore NetFrameworkAKS.sln

# 3. Build the solution
msbuild NetFrameworkAKS.sln /p:Configuration=Release /p:Platform="Any CPU"

# 4. Build Docker image (debug version)
docker build -f Dockerfile.debug -t netframework-aks:debug .

# 5. Connect to your AKS cluster
az aks get-credentials --resource-group <your-rg> --name <your-aks-cluster>

# 6. Push to ACR and deploy (see deployment scripts)
.\scripts\deploy-to-aks.ps1 -AcrName <your-acr> -ResourceGroup <your-rg>
```

---

## 🔍 Remote Debugging Checklist for AKS Windows Containers

### Pre-Deployment Checklist

- [ ] **Solution built in Debug or Release configuration with symbols (.pdb files)**
  - Verify: Check `bin\Release\` for `.pdb` files alongside `.dll` files
  
- [ ] **Dockerfile includes Visual Studio Remote Debugger installation**
  - Verify: `Dockerfile.debug` contains `choco install visualstudio2022-remotetools`
  
- [ ] **Debugging ports (4024, 4025) exposed in Dockerfile**
  - Verify: `EXPOSE 80 4024 4025` in Dockerfile
  
- [ ] **Remote debugger starts automatically in container**
  - Verify: `start.ps1` script launches `msvsmon.exe`
  
- [ ] **Kubernetes deployment exposes debug ports**
  - Verify: `deployment-debug.yaml` includes containerPort 4024 and 4025
  
- [ ] **Windows node pool exists in AKS cluster**
  - Verify: `kubectl get nodes -o wide` shows Windows nodes
  
- [ ] **Container images pushed to ACR with correct tags**
  - Verify: `az acr repository show-tags -n <acr-name> --repository netframework-aks`

### Post-Deployment Checklist

- [ ] **Pod is running and healthy**
  - Verify: `kubectl get pods -n netframework-debug -l app=netframework-app,version=debug`
  
- [ ] **Application responds to HTTP requests**
  - Verify: `kubectl port-forward -n netframework-debug svc/netframework-app-debug 8080:80`
  - Browse: `http://localhost:8080`
  
- [ ] **Remote debugger is listening inside container**
  - Verify: `kubectl exec -n netframework-debug <pod-name> -- powershell "Get-Process msvsmon"`
  
- [ ] **Source code matches deployed binaries**
  - Verify: Same git commit or version tag
  
- [ ] **Symbol files (.pdb) available locally**
  - Verify: `.pdb` files in local `bin\Release\` directory

### Network Connectivity Checklist

- [ ] **kubectl port-forward establishes connection**
  - Verify: `kubectl port-forward -n netframework-debug svc/netframework-app-debug 4024:4024`
  
- [ ] **No firewall blocking local port 4024**
  - Verify: `Test-NetConnection -ComputerName localhost -Port 4024`
  
- [ ] **Network policies allow debug traffic (if enabled)**
  - Verify: Check AKS network policies
  
- [ ] **VPN/corporate proxy not interfering**
  - Verify: Direct connectivity test

---

## 📖 Step-by-Step: Connecting to AKS Containers and Debugging

### Step 1: Deploy the Application to AKS

#### 1.1 Build the Application

```powershell
# Navigate to project directory
cd c:\Projects\dotnet-debugger

# Restore NuGet packages
nuget restore NetFrameworkAKS.sln

# Build in Release mode with symbols
msbuild NetFrameworkAKS.sln /p:Configuration=Release /p:Platform="Any CPU" /p:DebugType=full
```

#### 1.2 Build and Push Docker Image

```powershell
# Login to Azure Container Registry
az acr login --name <your-acr-name>

# Build debug image
docker build -f Dockerfile.debug -t <your-acr-name>.azurecr.io/netframework-aks:debug .

# Push to ACR
docker push <your-acr-name>.azurecr.io/netframework-aks:debug
```

#### 1.3 Update Kubernetes Manifests

Edit `k8s/deployment-debug.yaml`:

```yaml
image: <your-acr-name>.azurecr.io/netframework-aks:debug
```

#### 1.4 Deploy to AKS

```powershell
# Create namespace and configmap
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmap.yaml

# Deploy the application
kubectl apply -f k8s/deployment-debug.yaml
kubectl apply -f k8s/service.yaml

# Wait for pod to be ready
kubectl wait --for=condition=ready pod -n netframework-debug -l app=netframework-app,version=debug --timeout=300s
```

#### 1.5 Verify Deployment

```powershell
# Check pod status
kubectl get pods -n netframework-debug -o wide

# Check pod logs
kubectl logs -n netframework-debug -l app=netframework-app,version=debug

# Test application
kubectl port-forward -n netframework-debug svc/netframework-app-debug 8080:80
# Open browser: http://localhost:8080
```

### Step 2: Establish Port Forwarding for Debug Access

**Option A: Using kubectl port-forward (Recommended for Security)**

```powershell
# Forward both HTTP and debug ports
kubectl port-forward -n netframework-debug svc/netframework-app-debug 4024:4024 80:80

# Keep this terminal window open during debugging session
```

**Option B: Using LoadBalancer Service (Less Secure)**

```yaml
# Modify service.yaml to expose debug service
apiVersion: v1
kind: Service
metadata:
  name: netframework-app-debug-external
  namespace: netframework-debug
spec:
  type: LoadBalancer
  selector:
    app: netframework-app
    version: debug
  ports:
  - name: debug
    port: 4024
    targetPort: 4024
```

⚠️ **Security Warning**: Exposing debug ports via LoadBalancer is NOT recommended for production or sensitive environments.

### Step 3: Verify Remote Debugger is Running

```powershell
# Get pod name
$podName = kubectl get pod -n netframework-debug -l app=netframework-app,version=debug -o jsonpath='{.items[0].metadata.name}'

# Check if remote debugger process is running
kubectl exec -n netframework-debug $podName -- powershell "Get-Process msvsmon -ErrorAction SilentlyContinue"

# Expected output: Shows msvsmon.exe process details

# Check listening ports
kubectl exec -n netframework-debug $podName -- powershell "netstat -ano | Select-String '4024'"
```

### Step 4: Prepare Local Environment

#### 4.1 Ensure Source Code Matches Deployed Version

```powershell
# Verify git commit or version tag
git log -1 --oneline

# Make sure this matches the deployed container version
```

#### 4.2 Verify Symbol Files Exist Locally

```powershell
# Check for .pdb files
Get-ChildItem -Path ".\src\NetFrameworkAKS\bin\Release" -Filter "*.pdb" -Recurse

# Should show NetFrameworkAKS.pdb
```

#### 4.3 Configure Symbol Paths (Visual Studio)

**Note**: When your solution is open in Visual Studio, it automatically finds PDB files in your project's output directories. Manual configuration is typically not needed.

**If symbols don't load automatically during debugging:**

1. While debugging, go to **Debug** > **Windows** > **Modules** (Ctrl+Alt+U)
2. Find `NetFrameworkAKS.dll` in the list
3. Right-click and select **Load Symbols**
4. Browse to: `C:\Projects\dotnet-debugger\src\NetFrameworkAKS\bin\Release\NetFrameworkAKS.pdb`

**Optional: Configure symbol cache directory:**

1. Go to **Tools** > **Options** > **Debugging** > **Symbols**
2. Update "Cache symbols in this directory" to: `C:\Symbols`
3. Check "Microsoft Symbol Servers" (optional - for framework symbols)

**Advanced**: To add custom symbol locations (rarely needed):
- Click the folder icon with a plus sign (➕) in the toolbar
- Browse to: `C:\Projects\dotnet-debugger\src\NetFrameworkAKS\bin\Release`

---

## 🔧 Attaching Visual Studio to Windows Containers

### Method 1: Attach to Process via Remote Debugger ✅ (Recommended - Production Ready)

This is the **proven, reliable method** that works on all Visual Studio 2022 versions for .NET Framework Windows containers.

#### Step 1: Start Port Forwarding

```powershell
# In a dedicated PowerShell terminal
kubectl port-forward -n netframework-debug svc/netframework-app-debug 4024:4024

# Leave this running
```

#### Step 2: Attach Visual Studio Debugger

1. Open Visual Studio 2022
2. Open the solution: `NetFrameworkAKS.sln`
3. Go to **Debug** > **Attach to Process** (or press `Ctrl+Alt+P`)
4. In "Attach to Process" dialog:
   - **Connection type**: Select **Remote (no authentication)**
   - **Connection target**: Enter `localhost:4024`
   - Click **Refresh** (may take 5-10 seconds)
5. In the process list, find and select **`w3wp.exe`**
   - This is the IIS worker process running your application
   - Filter by "Show processes from all users" if needed
6. **Attach to**: Click **Select** and choose **Managed (v4.x)**
7. Click **Attach**

#### Step 3: Set Breakpoints and Test

1. Open `Controllers\HomeController.cs`
2. Set a breakpoint in the `TestBreakpoint` method (line ~28)
3. In your browser, navigate to:
   ```
   http://localhost:8080/Home/TestBreakpoint?value=test
   ```
4. Visual Studio should break at your breakpoint
5. Use F10 (Step Over), F11 (Step Into), F5 (Continue) to debug

### Method 2: Using Visual Studio Attach to Kubernetes Process ⚠️ (Experimental - Optional)

⚠️ **Important**: This feature is **experimental and not widely available** in standard Visual Studio 2022 releases (including 17.14.x). It's primarily designed for .NET Core/Linux containers, not .NET Framework Windows containers.

**Current Status**: 
- ❌ Not available in most VS 2022 standard editions
- ⚠️ Only in specific preview builds (17.8-17.10 preview)
- ⚠️ Not officially documented for Windows containers
- ✅ Method 1 above is the officially supported approach

**If available in your version** (check **Debug** > **Other Debug Targets**):

1. Open Visual Studio 2022
2. Go to **Debug** > **Other Debug Targets** > **Debug Kubernetes Process** or **Debug Containerized Process**
3. Select your AKS cluster
4. Select namespace: `netframework-debug`
5. Select pod starting with `netframework-app-debug`
6. Select process: `w3wp.exe`
7. Click **Attach**

**Recommendation**: Use Method 1 for all production debugging scenarios.

---

## 📝 Attaching Visual Studio Code to Windows Containers

### Prerequisites for VS Code

```powershell
# Install C# extension
code --install-extension ms-dotnettools.csharp

# Install Kubernetes extension
code --install-extension ms-kubernetes-tools.vscode-kubernetes-tools
```

### Step 1: Start Port Forwarding

```powershell
# In VS Code integrated terminal or external PowerShell
kubectl port-forward -n netframework-debug svc/netframework-app-debug 4024:4024 80:80
```

### Step 2: Configure VS Code Launch Configuration

The repository includes pre-configured `.vscode/launch.json`. To use it:

1. Open project in VS Code: `code c:\Projects\dotnet-debugger`
2. Review `.vscode/launch.json` (already created)
3. Make sure kubectl context is set to your AKS cluster

### Step 3: Start Debugging

1. Open VS Code
2. Open `Controllers\HomeController.cs`
3. Set a breakpoint in `TestBreakpoint` method
4. Press `F5` or click **Run** > **Start Debugging**
5. Select configuration: **"Attach to AKS Container (kubectl port-forward)"**
6. VS Code will attempt to attach to `w3wp.exe` process
7. Navigate to `http://localhost:8080/Home/TestBreakpoint?value=test`
8. Debugger should hit your breakpoint

### Step 4: Advanced VS Code Debugging

#### Using Tasks for Automation

Run pre-configured tasks via `Ctrl+Shift+P` > **Tasks: Run Task**:

- **kubectl-port-forward-debug**: Automatically establish port forwarding
- **kubectl-logs-debug**: Stream pod logs
- **build**: Build the solution
- **docker-build-debug**: Build Docker debug image

#### Remote Debugging Tips for VS Code

1. **Enable verbose logging**: Add to `launch.json`:
   ```json
   "logging": {
     "moduleLoad": true,
     "trace": true
   }
   ```

2. **Source file mapping**: Already configured in `launch.json`:
   ```json
   "sourceFileMap": {
     "C:\\inetpub\\wwwroot\\app": "${workspaceFolder}/src/NetFrameworkAKS"
   }
   ```

---

## 🚨 Understanding "Frame not in module" Behavior in IIS

### What is "Frame not in module"?

When debugging IIS-hosted applications in containers, you may see **"Frame not in module"** in the call stack. This indicates that:

1. The debugger has a stack frame (function call) in memory
2. But it cannot find the corresponding source code or symbols (.pdb)

### Common Causes in Containerized IIS

#### Cause 1: Symbol Path Mismatch

**Problem**: The debugger is looking for symbols in the wrong location.

**Solution**:

```powershell
# Verify PDB files are in the container
kubectl exec -n netframework-debug <pod-name> -- powershell "Get-ChildItem C:\inetpub\wwwroot\app -Filter *.pdb"

# Expected: NetFrameworkAKS.pdb should be present
```

In Visual Studio:
- **Tools** > **Options** > **Debugging** > **Symbols**
- Add path: `C:\Projects\dotnet-debugger\src\NetFrameworkAKS\bin\Release`
- Enable "Load only specified modules"

#### Cause 2: Source Code Version Mismatch

**Problem**: Local source code doesn't match deployed binary.

**Solution**:

```powershell
# Check assembly version in container
kubectl exec -n netframework-debug <pod-name> -- powershell `
  "[System.Reflection.Assembly]::LoadFrom('C:\inetpub\wwwroot\app\bin\NetFrameworkAKS.dll').GetName().Version"

# Compare with local version
# Open Properties\AssemblyInfo.cs and verify [AssemblyVersion]
```

**Fix**: Rebuild and redeploy if versions don't match.

#### Cause 3: Optimized Code (Release Build)

**Problem**: Release builds are optimized, making some code non-debuggable.

**Solution**:

Edit `NetFrameworkAKS.csproj`:

```xml
<PropertyGroup Condition=" '$(Configuration)|$(Platform)' == 'Release|AnyCPU' ">
  <DebugSymbols>true</DebugSymbols>
  <DebugType>full</DebugType>
  <Optimize>false</Optimize>  <!-- Changed from true -->
  <DefineConstants>TRACE</DefineConstants>
</PropertyGroup>
```

Rebuild:

```powershell
msbuild NetFrameworkAKS.sln /p:Configuration=Release /p:Optimize=false /p:DebugType=full
```

#### Cause 4: IIS Application Pool Recycling

**Problem**: IIS application pool recycled, loading a different version of the assembly.

**Solution**:

```powershell
# Check IIS application pool status in container
kubectl exec -n netframework-debug <pod-name> -- powershell `
  "Import-Module WebAdministration; Get-WebAppPoolState DefaultAppPool"

# Restart IIS if needed
kubectl exec -n netframework-debug <pod-name> -- powershell "iisreset"

# Reattach debugger
```

#### Cause 5: Source File Path Mapping

**Problem**: Debugger can't map container paths to local source.

**Solution**:

In Visual Studio:
- **Tools** > **Options** > **Debugging** > **General**
- Check "Enable source server support"
- Uncheck "Require source files to exactly match the original version"

In VS Code `launch.json`:

```json
"sourceFileMap": {
  "C:\\inetpub\\wwwroot\\app": "${workspaceFolder}/src/NetFrameworkAKS",
  "C:\\Windows\\Microsoft.NET\\Framework64\\v4.0.30319": "C:\\Windows\\Microsoft.NET\\Framework64\\v4.0.30319"
}
```

### Diagnostic Steps for "Frame not in module"

```powershell
# 1. Verify remote debugger connection
kubectl exec -n netframework-debug <pod-name> -- powershell "Get-Process msvsmon"

# 2. Check deployed assemblies
kubectl exec -n netframework-debug <pod-name> -- powershell `
  "Get-ChildItem C:\inetpub\wwwroot\app\bin -Filter *.dll | Select-Object Name, LastWriteTime, Length"

# 3. Verify PDB files exist
kubectl exec -n netframework-debug <pod-name> -- powershell `
  "Get-ChildItem C:\inetpub\wwwroot\app\bin -Filter *.pdb | Select-Object Name, LastWriteTime, Length"

# 4. Check IIS worker process
kubectl exec -n netframework-debug <pod-name> -- powershell `
  "Get-Process w3wp | Select-Object Id, StartTime, Modules | Format-List"
```

---

## ⚙️ Recommended Configurations for Successful Debugging

### 1. Container Configuration

#### Dockerfile Best Practices

```dockerfile
# Use specific Windows Server version
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.8-windowsservercore-ltsc2022

# Install debugging tools
RUN choco install visualstudio2022-remotetools -y --no-progress

# Copy PDB files along with DLLs
COPY ./src/NetFrameworkAKS/bin/Release/. /inetpub/wwwroot/app/

# Ensure symbols are included
# Do NOT use --no-debug or strip symbols
```

#### Kubernetes Deployment Settings

```yaml
spec:
  containers:
  - name: netframework-app
    # Use Debug tag for debugging workloads
    image: your-acr.azurecr.io/netframework-aks:debug
    
    # Ensure sufficient resources
    resources:
      requests:
        memory: "2Gi"
        cpu: "1000m"
      limits:
        memory: "4Gi"
        cpu: "2000m"
    
    # Expose debug ports
    ports:
    - containerPort: 4024
      name: debug
    - containerPort: 4025
      name: debug-discovery
    
    # Run as administrator for debugging
    securityContext:
      windowsOptions:
        runAsUserName: "ContainerAdministrator"
```

### 2. Visual Studio Configuration

#### Recommended Settings

**Tools** > **Options** > **Debugging**:

- **General**:
  - ✅ Enable Just My Code (can disable for system debugging)
  - ✅ Enable source server support
  - ✅ Enable source link support
  - ❌ Require source files to exactly match original (uncheck)
  - ✅ Warn if no symbols on launch
  
- **Symbols**:
  - Add symbol file locations:
    - `C:\Projects\dotnet-debugger\src\NetFrameworkAKS\bin\Release`
  - Cache symbols to: `C:\Symbols`
  - ✅ Microsoft Symbol Servers (optional)
  
- **Edit and Continue**:
  - ✅ Enable Edit and Continue (requires Debug build)

### 3. Network Configuration

#### Port Forwarding Configuration

**For kubectl port-forward:**

```powershell
# Forward multiple ports in one command
kubectl port-forward -n netframework-debug svc/netframework-app-debug 80:80 4024:4024 4025:4025

# Use --address to bind to specific interface
kubectl port-forward --address 127.0.0.1 -n netframework-debug svc/netframework-app-debug 4024:4024
```

#### Firewall Rules

```powershell
# Allow inbound connections on debug ports (if needed)
New-NetFirewallRule -DisplayName "VS Remote Debugger" -Direction Inbound -LocalPort 4024,4025 -Protocol TCP -Action Allow

# Verify firewall rule
Get-NetFirewallRule -DisplayName "VS Remote Debugger"
```

### 4. Build Configuration

#### MSBuild Settings for Debugging

```xml
<PropertyGroup Condition=" '$(Configuration)|$(Platform)' == 'Release|AnyCPU' ">
  <!-- Generate full symbols -->
  <DebugSymbols>true</DebugSymbols>
  <DebugType>full</DebugType>
  
  <!-- Reduce optimizations for debugging -->
  <Optimize>false</Optimize>
  
  <!-- Include debug constants -->
  <DefineConstants>TRACE;DEBUG</DefineConstants>
  
  <!-- Embed symbols in assembly (optional) -->
  <EmbedAllSources>true</EmbedAllSources>
</PropertyGroup>
```

#### Build Command

```powershell
msbuild NetFrameworkAKS.sln `
  /p:Configuration=Release `
  /p:Platform="Any CPU" `
  /p:DebugType=full `
  /p:DebugSymbols=true `
  /p:Optimize=false
```

### 5. AKS Cluster Configuration

#### Windows Node Pool Requirements

```bash
# Create Windows node pool with sufficient resources
az aks nodepool add \
  --resource-group <your-rg> \
  --cluster-name <your-aks> \
  --name winnp \
  --node-count 2 \
  --node-vm-size Standard_D4s_v3 \
  --os-type Windows \
  --os-sku Windows2022 \
  --max-pods 30
```

#### Network Policy (Optional)

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-debug-access
  namespace: netframework-debug
spec:
  podSelector:
    matchLabels:
      app: netframework-app
      version: debug
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector: {}
    ports:
    - protocol: TCP
      port: 4024
    - protocol: TCP
      port: 4025
```

### 6. Security Considerations

#### ⚠️ Debug Images Should NOT Be Used in Production

- **Separate Docker images**: Always use `Dockerfile.production` for production
- **Remove debug symbols**: Production images should not include `.pdb` files
- **Disable remote debugger**: Production images should not include `msvsmon.exe`
- **Restrict network access**: Debug ports should only be accessible via `kubectl port-forward`

#### Securing Debug Access

```yaml
# Use separate namespace for debug workloads
metadata:
  namespace: netframework-debug
  
# Apply RBAC to limit access
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  namespace: netframework-debug
  name: debug-access
rules:
- apiGroups: [""]
  resources: ["pods", "pods/log", "pods/portforward"]
  verbs: ["get", "list", "create"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: debug-access-binding
  namespace: netframework-debug
subjects:
- kind: User
  name: developer@example.com
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: debug-access
  apiGroup: rbac.authorization.k8s.io
```

---

## 🔧 Troubleshooting

### Issue 1: Cannot Connect to Remote Debugger

**Symptoms**:
- Visual Studio shows "Unable to connect to the remote computer"
- Connection times out on port 4024

**Solutions**:

```powershell
# 1. Verify pod is running
kubectl get pods -n netframework-debug -l app=netframework-app,version=debug

# 2. Check if msvsmon is running
$podName = kubectl get pod -n netframework-debug -l app=netframework-app,version=debug -o jsonpath='{.items[0].metadata.name}'
kubectl exec -n netframework-debug $podName -- powershell "Get-Process msvsmon -ErrorAction SilentlyContinue"

# 3. Verify port forwarding
kubectl port-forward -n netframework-debug $podName 4024:4024 --v=5

# 4. Test local port
Test-NetConnection -ComputerName localhost -Port 4024

# 5. Check pod logs
kubectl logs -n netframework-debug $podName --tail=50
```

### Issue 2: Breakpoints Not Binding

**Symptoms**:
- Breakpoints show as hollow circles (not filled)
- Message: "The breakpoint will not currently be hit. No symbols have been loaded for this document."

**Solutions**:

```powershell
# 1. Verify PDB files exist locally
Get-ChildItem -Path ".\src\NetFrameworkAKS\bin\Release" -Filter "*.pdb"

# 2. Check symbol paths in Visual Studio
# Tools > Options > Debugging > Symbols
# Ensure local bin directory is added

# 3. Clear Visual Studio symbol cache
Remove-Item -Path "$env:LOCALAPPDATA\Temp\SymbolCache" -Recurse -Force

# 4. Rebuild with full debug symbols
msbuild NetFrameworkAKS.sln /p:Configuration=Release /p:DebugType=full /t:Rebuild

# 5. Manually load symbols in Visual Studio
# Debug > Windows > Modules
# Right-click NetFrameworkAKS.dll > Load Symbols
```

### Issue 3: Source Code Not Found

**Symptoms**:
- "Source Not Available" when hitting breakpoint
- Call stack shows frames but no source

**Solutions**:

Check source file mapping in Visual Studio:
- **Tools** > **Options** > **Debugging** > **General**
- Uncheck "Require source files to exactly match the original version"

Verify source-to-container path mapping:

```json
// For VS Code: .vscode/launch.json
"sourceFileMap": {
  "C:\\inetpub\\wwwroot\\app": "${workspaceFolder}/src/NetFrameworkAKS"
}
```

### Issue 4: w3wp.exe Process Not Found

**Symptoms**:
- Cannot find `w3wp.exe` in "Attach to Process" list
- Application not loaded in IIS

**Solutions**:

```powershell
# 1. Verify IIS is running
kubectl exec -n netframework-debug $podName -- powershell "Get-Service W3SVC"

# 2. Trigger application load
kubectl port-forward -n netframework-debug $podName 8080:80
# Navigate to http://localhost:8080 in browser

# 3. Check w3wp.exe after page load
kubectl exec -n netframework-debug $podName -- powershell "Get-Process w3wp"

# 4. Restart IIS if needed
kubectl exec -n netframework-debug $podName -- powershell "iisreset"
```

### Issue 5: Container Crashes or Restarts

**Symptoms**:
- Pod shows `CrashLoopBackOff` or `Error` status
- Container restarts repeatedly

**Solutions**:

```powershell
# 1. Check pod events
kubectl describe pod -n netframework-debug $podName

# 2. View container logs
kubectl logs -n netframework-debug $podName --previous

# 3. Check resource limits
kubectl top pod -n netframework-debug $podName

# 4. Increase memory if OOMKilled
# Edit deployment-debug.yaml:
resources:
  limits:
    memory: "4Gi"  # Increase from 2Gi

# 5. Check Windows node status
kubectl describe node -l kubernetes.io/os=windows
```

### Issue 6: Slow Container Startup

**Symptoms**:
- Container takes 5+ minutes to start
- Readiness probe fails repeatedly

**Solutions**:

```yaml
# Adjust probe timings in deployment
readinessProbe:
  httpGet:
    path: /Diagnostics/Health
    port: 80
  initialDelaySeconds: 120  # Increase from 30
  periodSeconds: 15
  timeoutSeconds: 10
  failureThreshold: 5
```

### Issue 7: Authentication Errors with Remote Debugger

**Symptoms**:
- "Authentication failed" when attaching
- Certificate validation errors

**Solutions**:

Visual Studio Remote Debugger is configured with `/noauth` flag in `Dockerfile.debug`:

```powershell
Start-Process "msvsmon.exe" -ArgumentList "/noauth", "/anyuser", "/silent"
```

If authentication is required:
1. Remove `/noauth` and `/anyuser` flags
2. Configure Windows authentication in container
3. Use domain credentials when attaching

---

## 📚 Additional Resources

### Microsoft Documentation

- [Remote Debugging](https://learn.microsoft.com/en-us/visualstudio/debugger/remote-debugging)
- [Debugging in Visual Studio](https://learn.microsoft.com/en-us/visualstudio/debugger/)
- [AKS Windows Containers](https://learn.microsoft.com/en-us/azure/aks/windows-container-cli)
- [Troubleshoot symbol loading](https://learn.microsoft.com/en-us/visualstudio/debugger/specify-symbol-dot-pdb-and-source-files-in-the-visual-studio-debugger)

### Tools

- [Visual Studio Remote Tools](https://visualstudio.microsoft.com/downloads/#remote-tools-for-visual-studio-2022)
- [kubectl cheat sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)
- [Azure CLI reference](https://learn.microsoft.com/en-us/cli/azure/)

### Repository Structure

```
dotnet-debugger/
├── src/
│   └── NetFrameworkAKS/          # ASP.NET MVC application
│       ├── Controllers/
│       ├── Views/
│       └── Web.config
├── k8s/                           # Kubernetes manifests
│   ├── namespace.yaml
│   ├── deployment-debug.yaml
│   ├── deployment-production.yaml
│   └── service.yaml
├── scripts/                       # Deployment automation
│   ├── deploy-to-aks.ps1
│   └── setup-port-forward.ps1
├── Dockerfile.debug               # Debug image with remote tools
├── Dockerfile.production          # Production-optimized image
├── .vscode/                       # VS Code configuration
│   ├── launch.json
│   └── tasks.json
└── README.md                      # This file
```

---

## 🤝 Contributing

Contributions are welcome! Please submit issues or pull requests for:
- Additional debugging scenarios
- Performance optimizations
- Security improvements
- Documentation updates

---

## 📄 License

This sample is provided as-is for educational purposes.

---

## 🆘 Support

For issues specific to:
- **AKS**: [Azure Support](https://azure.microsoft.com/support/)
- **Visual Studio**: [Visual Studio Support](https://visualstudio.microsoft.com/support/)
- **This sample**: Open an issue in this repository

---

**Happy Debugging! 🐛🔍**
