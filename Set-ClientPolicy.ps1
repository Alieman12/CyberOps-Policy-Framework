[CmdletBinding()]
param([switch]$Provision,[ValidateSet('1','2')][string]$Version='1')
$ErrorActionPreference='Stop'
$dir=Join-Path $env:LOCALAPPDATA 'CyberOpsQ3'
New-Item -ItemType Directory -Path $dir -Force | Out-Null
if ($Provision) {
    if (!([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Use elevated 64-bit Windows PowerShell.' }
    if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { throw 'Use a standalone lab PC only.' }
    if (Get-LocalUser -Name LabAdmin -ErrorAction SilentlyContinue) { throw 'LabAdmin exists. No account or policy changes made.' }
    if (Test-Path "$dir\baseline.inf") { throw 'Existing baseline found. Review the prior run.' }
    secedit.exe /export /cfg "$dir\baseline.inf" /areas SECURITYPOLICY /quiet
    if ($LASTEXITCODE -ne 0) { throw 'Cannot export account policy.' }
    $before=Get-Content "$dir\baseline.inf"
    function Read-Setting($key) {
        $line=$before | Where-Object { $_ -match "^$key\s*=" } | Select-Object -First 1
        if (!$line) { throw "Missing baseline $key" }
        [int]($line.Split('=')[1].Trim())
    }
    $min=Read-Setting 'MinimumPasswordLength'
    $hist=Read-Setting 'PasswordHistorySize'
    $newMin=[Math]::Max(12,[int]$min)
    $newHist=[Math]::Max(5,[int]$hist)
    Write-Host "All local users: minimum length $min -> $newMin and history $hist -> $newHist. LabAdmin will be disabled in Users."
    if ((Read-Host 'Type LAB on an authorized test PC to proceed') -ne 'LAB') { return }
    $pw=Read-Host 'Unique lab password meeting the proposed minimum' -AsSecureString
    if ($pw.Length -lt $newMin) { throw 'Password too short.' }
    $group=Get-LocalGroup -SID 'S-1-5-32-545'
    $u=New-LocalUser -Name LabAdmin -Disabled -Description 'CyberOps Q3 lab only' -Password $pw
    $u.SID.Value | Set-Content "$dir\created.sid"
    if ($u.SID.Value -notin (Get-LocalGroupMember -Group $group | ForEach-Object {$_.SID.Value})) {
        Add-LocalGroupMember -Group $group -Member $u
    }
    if ($min -lt 12) {
        net.exe accounts /minpwlen:12
        if ($LASTEXITCODE) { throw 'Minimum length failed. Review baseline.' }
    }
    if ($hist -lt 5) {
        net.exe accounts /uniquepw:5
        if ($LASTEXITCODE) { throw 'History failed. Review baseline.' }
    }
    Get-LocalUser -Name LabAdmin
    net.exe accounts
    return
}
if (!(Test-Path "$dir\original.txt")) {
    [string](Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper | Set-Content "$dir\original.txt"
}
$root='https://raw.githubusercontent.com/Alieman12/CyberOps-Policy-Framework/main'
$png="$dir\wall-$Version.png"
Invoke-WebRequest -UseBasicParsing -Uri "$root/wall-$Version.png" -OutFile "$png.tmp" -TimeoutSec 25
Add-Type -AssemblyName System.Drawing
$pic=[Drawing.Image]::FromFile("$png.tmp")
try {
    if ($pic.Width -ne 1920 -or $pic.Height -ne 1080 -or $pic.RawFormat.Guid -ne [Drawing.Imaging.ImageFormat]::Png.Guid) { throw 'Unexpected wallpaper' }
} finally { $pic.Dispose() }
Move-Item "$png.tmp" $png -Force
if (!('Q3Desktop' -as [type])) {
    Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public static class Q3Desktop {
 [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
 public static extern bool SystemParametersInfo(int action,int arg,string path,int flags);
}
'@
}
if (![Q3Desktop]::SystemParametersInfo(20,0,$png,3)) { throw 'Wallpaper change failed' }
if ((Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper -ne $png) { throw 'Check desktop policy.' }
"$([DateTime]::UtcNow.ToString('o')) $env:COMPUTERNAME release=$Version SHA256=$((Get-FileHash $png).Hash)" | Tee-Object -FilePath "$dir\changes.log" -Append
