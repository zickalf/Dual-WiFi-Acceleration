# Build script for Dual Wi-Fi Acceleration v2.4.1
# Created by Zico Risky Alfiansyah
param(
    [string]$Version = "2.4.1",
    [string]$Keystore = "$PSScriptRoot\dualwifi.jks",
    [string]$KeyPass = "android123"
)

$ErrorActionPreference = 'Stop'
$proj = $PSScriptRoot
$build = "$proj\build"
$dist = "$proj\dist"
New-Item -ItemType Directory -Path $build, $dist -Force | Out-Null

$sdk = "$env:LOCALAPPDATA\Android\Sdk"
if (-not (Test-Path $sdk)) { throw "Android SDK not found at $sdk" }
$bt = (Get-ChildItem "$sdk\build-tools" | Sort-Object Name -Descending | Select-Object -First 1).FullName
$jar = (Get-ChildItem "$sdk\platforms\android-*\android.jar" | Sort-Object FullName -Descending | Select-Object -First 1).FullName
Write-Host "Building Dual Wi-Fi v$Version | Build-Tools: $bt"

# 1. Compile wpactrl.dex
$wpaClasses = "$build\wpa_classes"
$wpaDex = "$build\wpa_dex"
if (Test-Path $wpaClasses) { Remove-Item $wpaClasses -Recurse -Force }
if (Test-Path $wpaDex) { Remove-Item $wpaDex -Recurse -Force }
New-Item -ItemType Directory -Path $wpaClasses, $wpaDex -Force | Out-Null
& javac -source 11 -target 11 -classpath $jar -d $wpaClasses "$proj\daemon_src\com\antigravity\dualwifi\WpaCtrl.java"
if ($LASTEXITCODE -ne 0) { throw "WpaCtrl javac failed" }
& "$bt\d8.bat" --lib $jar --output $wpaDex "$wpaClasses\com\antigravity\dualwifi\WpaCtrl.class"
if ($LASTEXITCODE -ne 0) { throw "WpaCtrl d8 failed" }
Copy-Item "$wpaDex\classes.dex" "$build\wpactrl.dex" -Force

# 2. Compile App Java -> DEX -> APK
$classes = "$build\classes"
$dexDir = "$build\dex"
if (Test-Path $classes) { Remove-Item $classes -Recurse -Force }
if (Test-Path $dexDir) { Remove-Item $dexDir -Recurse -Force }
New-Item -ItemType Directory -Path $classes, $dexDir -Force | Out-Null

$javaFiles = (Get-ChildItem "$proj\src" -Filter *.java -Recurse).FullName
& javac -source 11 -target 11 -classpath $jar -d $classes $javaFiles
if ($LASTEXITCODE -ne 0) { throw "App javac failed" }

$classFiles = (Get-ChildItem $classes -Filter *.class -Recurse).FullName
& "$bt\d8.bat" --lib $jar --output $dexDir $classFiles
if ($LASTEXITCODE -ne 0) { throw "App d8 failed" }

$resZip = "$build\res.zip"
& "$bt\aapt2.exe" compile --dir "$proj\res" -o $resZip
if ($LASTEXITCODE -ne 0) { throw "aapt2 compile failed" }

$unaligned = "$build\DualWiFi-unaligned.apk"
& "$bt\aapt2.exe" link -I $jar --manifest "$proj\AndroidManifest.xml" -A "$proj\assets" -o $unaligned $resZip
if ($LASTEXITCODE -ne 0) { throw "aapt2 link failed" }

Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($unaligned, 'Update')
$old = $zip.GetEntry('classes.dex')
if ($old) { $old.Delete() }
[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$dexDir\classes.dex", 'classes.dex', 'Optimal') | Out-Null
$zip.Dispose()

$aligned = "$build\DualWiFi-aligned.apk"
if (Test-Path $aligned) { Remove-Item $aligned -Force }
& "$bt\zipalign.exe" -p -f 4 $unaligned $aligned
if ($LASTEXITCODE -ne 0) { throw "zipalign failed" }

if (-not (Test-Path $Keystore)) {
    Write-Host "Generating debug signing keystore at $Keystore ..."
    & keytool -genkey -v -keystore $Keystore -alias dualwifi -keyalg RSA -keysize 2048 -validity 10000 -storepass $KeyPass -keypass $KeyPass -dname "CN=Zico Risky Alfiansyah, OU=OpenSource, O=DualWiFi, C=ID"
}

# Clean old dist releases
Get-ChildItem $dist -File -ErrorAction SilentlyContinue | Remove-Item -Force

$finalApk = "$dist\DualWiFi-v$Version.apk"
& "$bt\apksigner.bat" sign --ks $Keystore --ks-pass "pass:$KeyPass" --key-pass "pass:$KeyPass" --out $finalApk $aligned
if ($LASTEXITCODE -ne 0) { throw "apksigner failed" }
Copy-Item $finalApk "$build\DualWiFi.apk" -Force

# 3. Package Flashable Magisk / KernelSU / SukiSU / BakaSU / APatch Module ZIP (POSIX forward slashes)
$stage = "$build\module_stage"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Path "$stage\bin", "$stage\META-INF\com\google\android" -Force | Out-Null

function Write-LF($src, $dst) {
    $txt = (Get-Content $src -Raw).Replace("`r`n", "`n")
    [System.IO.File]::WriteAllBytes($dst, [System.Text.Encoding]::UTF8.GetBytes($txt))
}

Write-LF "$proj\module\module.prop" "$stage\module.prop"
Write-LF "$proj\module\service.sh" "$stage\service.sh"
Write-LF "$proj\module\customize.sh" "$stage\customize.sh"
Write-LF "$proj\module\META-INF\com\google\android\update-binary" "$stage\META-INF\com\google\android\update-binary"
Write-LF "$proj\module\META-INF\com\google\android\updater-script" "$stage\META-INF\com\google\android\updater-script"
Write-LF "$proj\dualwifi-ctl.sh" "$stage\bin\dualwifi-ctl.sh"
Copy-Item "$build\wpactrl.dex" "$stage\bin\wpactrl.dex" -Force
Copy-Item $finalApk "$stage\DualWiFi.apk" -Force

$modZip = "$dist\DualWiFi-Acceleration-v$Version-Module.zip"
if (Test-Path $modZip) { Remove-Item $modZip -Force }
$z = [System.IO.Compression.ZipFile]::Open($modZip, 'Create')
Get-ChildItem $stage -File -Recurse | ForEach-Object {
    $rel = $_.FullName.Substring($stage.Length + 1).Replace('\', '/')
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $_.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
}
$z.Dispose()

Write-Host "BUILD COMPLETE:"
Get-Item $finalApk, $modZip | Select-Object Name, Length
