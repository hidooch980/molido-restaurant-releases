# MOLIDO Store - full local data reset with backup first (physical access only)
# Windows 7 / PowerShell 2.0 compatible. No network use. Nothing is sent anywhere.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:Title = 'بازنشانی کامل داده مولیدو فروشگاه'

function Show-Fa($text, $icon) {
  [System.Windows.Forms.MessageBox]::Show($text, $script:Title,
    [System.Windows.Forms.MessageBoxButtons]::OK, $icon) | Out-Null
}
function Ask-Fa($text, $buttons) {
  return [System.Windows.Forms.MessageBox]::Show($text, $script:Title, $buttons,
    [System.Windows.Forms.MessageBoxIcon]::Warning)
}
function Get-TreeStats($path) {
  $files = @(Get-ChildItem -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue |
    Where-Object { -not $_.PSIsContainer })
  $bytes = 0
  foreach ($f in $files) { $bytes += $f.Length }
  return @{ Count = $files.Count; Bytes = $bytes }
}
function Format-MB($bytes) {
  return ('{0:N1}' -f ($bytes / 1MB)) + ' مگابایت'
}

try {
  # 1) Find installed editions' data folders (%APPDATA%\<productName>\data)
  $editions = @(
    @{ Name = 'Molido Store';      Label = 'نسخه اصلی (ویندوز ۱۰ و ۱۱)' },
    @{ Name = 'Molido Store Win7'; Label = 'نسخه ویندوز ۷' }
  )
  $found = @()
  foreach ($ed in $editions) {
    $userData = Join-Path $env:APPDATA $ed.Name
    $dataDir = Join-Path $userData 'data'
    if ((Test-Path (Join-Path $dataDir 'state.json')) -or
        (Test-Path (Join-Path $dataDir 'pgdata\PG_VERSION'))) {
      $ed.UserData = $userData
      $ed.DataDir = $dataDir
      $found += $ed
    }
  }
  if ($found.Count -eq 0) {
    Show-Fa ("داده‌ای از مولیدو فروشگاه روی این کامپیوتر پیدا نشد.`r`n" +
      "اگر برنامه را با کاربر ویندوز دیگری نصب کرده‌اید، این ابزار را با همان کاربر اجرا کنید.`r`n" +
      "چیزی حذف نشد.") 'Information'
    exit 0
  }
  $target = $found[0]
  if ($found.Count -gt 1) {
    $pick = Ask-Fa ("داده هر دو نسخه پیدا شد.`r`n`r`n" +
      "بله = بازنشانی نسخه اصلی (ویندوز ۱۰ و ۱۱)`r`n" +
      "خیر = بازنشانی نسخه ویندوز ۷`r`n" +
      "لغو = هیچ‌کدام، خروج بدون حذف") 'YesNoCancel'
    if ($pick -eq 'Cancel') { exit 0 }
    if ($pick -eq 'No') { $target = $found[1] }
  }

  $stats = Get-TreeStats $target.UserData

  # 2) First confirmation: explain exactly what happens
  $desktop = [Environment]::GetFolderPath('Desktop')
  if (-not $desktop) { $desktop = Join-Path $env:USERPROFILE 'Desktop' }
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $backupRoot = Join-Path $desktop ('Molido-Backup-Before-Reset-' + $stamp)
  $backupDir = Join-Path $backupRoot $target.Name

  $confirm = Ask-Fa (
    "بازنشانی کامل داده " + $target.Label + "`r`n`r`n" +
    "چه اتفاقی می‌افتد:`r`n" +
    "۱) اول از همه داده فعلی (" + (Format-MB $stats.Bytes) + "، " + $stats.Count + " فایل) روی دسکتاپ پشتیبان گرفته می‌شود:`r`n" +
    $backupRoot + "`r`n" +
    "۲) پشتیبان بررسی می‌شود؛ اگر کامل نباشد، هیچ‌چیز حذف نمی‌شود.`r`n" +
    "۳) بعد داده محلی برنامه کامل حذف می‌شود:`r`n" + $target.UserData + "`r`n" +
    "۴) اجرای بعدی برنامه مثل نصب تازه است: ثبت‌نام فروشگاه و مدیر از اول.`r`n`r`n" +
    "خود برنامه حذف نمی‌شود. داده قدیمی فقط داخل پشتیبان روی دسکتاپ می‌ماند؛ آن را خصوصی نگه دارید.`r`n`r`n" +
    "ادامه می‌دهید؟") 'YesNo'
  if ($confirm -ne 'Yes') { exit 0 }

  # 3) App (and its PostgreSQL) must be closed for a consistent backup
  $running = @(Get-Process -Name $target.Name -ErrorAction SilentlyContinue)
  if ($running.Count -gt 0) {
    $close = Ask-Fa ("برنامه مولیدو فروشگاه هنوز باز است.`r`n" +
      "برای پشتیبان سالم باید بسته شود. همین حالا خودکار ببندمش؟`r`n" +
      "(اگر فاکتور نیمه‌کاره‌ای باز است، اول خودتان آن را تمام کنید و خیر را بزنید.)") 'YesNo'
    if ($close -ne 'Yes') { exit 0 }
    foreach ($p in $running) { try { $p.Kill() } catch { } }
    # PostgreSQL child of the app: stop only instances from this install
    $installDir = Join-Path $env:LOCALAPPDATA ('Programs\' + $target.Name)
    foreach ($pg in @(Get-Process -Name 'postgres' -ErrorAction SilentlyContinue)) {
      try {
        if ($pg.Path -and $pg.Path.StartsWith($installDir, [StringComparison]::OrdinalIgnoreCase)) {
          $pg.Kill()
        }
      } catch { }
    }
    Start-Sleep -Seconds 3
    if (@(Get-Process -Name $target.Name -ErrorAction SilentlyContinue).Count -gt 0) {
      Show-Fa 'برنامه هنوز بسته نشده است. آن را دستی ببندید و دوباره این ابزار را اجرا کنید. چیزی حذف نشد.' 'Warning'
      exit 1
    }
  }

  # 4) Free-space check on the backup drive
  $drive = New-Object System.IO.DriveInfo ([System.IO.Path]::GetPathRoot($desktop))
  if ($drive.AvailableFreeSpace -lt ($stats.Bytes + 50MB)) {
    Show-Fa ("فضای خالی دسکتاپ برای پشتیبان کافی نیست.`r`n" +
      "لازم: " + (Format-MB $stats.Bytes) + " - خالی: " + (Format-MB $drive.AvailableFreeSpace) + "`r`n" +
      "چیزی حذف نشد.") 'Error'
    exit 1
  }

  # 5) Backup first, then verify it file-for-file by count and size
  New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
  Copy-Item -LiteralPath $target.UserData -Destination $backupDir -Recurse -Force
  $backupStats = Get-TreeStats $backupDir
  if ($backupStats.Count -ne $stats.Count -or $backupStats.Bytes -ne $stats.Bytes) {
    Show-Fa ("پشتیبان کامل نشد (فایل یا حجم برابر نیست)، پس هیچ‌چیز حذف نشد.`r`n" +
      "پشتیبان ناقص اینجاست، می‌توانید حذفش کنید:`r`n" + $backupRoot) 'Error'
    exit 1
  }

  # 6) Final confirmation right before deletion
  $final = Ask-Fa ("پشتیبان کامل و بررسی شد:`r`n" + $backupRoot + "`r`n`r`n" +
    "حالا داده محلی حذف شود و برنامه برای ثبت‌نام تازه آماده شود؟") 'YesNo'
  if ($final -ne 'Yes') {
    Show-Fa ("حذف انجام نشد؛ داده سر جایش است.`r`nپشتیبان روی دسکتاپ ماند:`r`n" + $backupRoot) 'Information'
    exit 0
  }

  # 7) Delete local data and verify
  Remove-Item -LiteralPath $target.UserData -Recurse -Force
  if (Test-Path $target.UserData) {
    Show-Fa ("بخشی از داده حذف نشد (شاید فایلی قفل است).`r`n" +
      "کامپیوتر را یک بار ری‌استارت کنید و ابزار را دوباره اجرا کنید.`r`n" +
      "پشتیبان سالم اینجاست:`r`n" + $backupRoot) 'Warning'
    exit 1
  }

  # 8) Log next to the backup (no secrets, paths and sizes only)
  $logLines = @(
    'بازنشانی کامل داده مولیدو فروشگاه',
    ('تاریخ: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')),
    ('نسخه: ' + $target.Label),
    ('داده حذف‌شده: ' + $target.UserData),
    ('پشتیبان: ' + $backupDir),
    ('فایل‌ها: ' + $stats.Count + ' - حجم: ' + (Format-MB $stats.Bytes)),
    'بازگردانی: برنامه را ببندید، پوشه پشتیبان را به %APPDATA% برگردانید تا جای پوشه حذف‌شده بنشیند.',
    'هشدار: داخل پشتیبان اطلاعات فروشگاه هست؛ آن را خصوصی نگه دارید و برای کسی نفرستید.'
  )
  [System.IO.File]::WriteAllLines((Join-Path $backupRoot 'reset-log-fa.txt'),
    $logLines, (New-Object System.Text.UTF8Encoding $true))

  # 9) Offer to launch the app straight into fresh registration
  $exe = Join-Path $env:LOCALAPPDATA ('Programs\' + $target.Name + '\' + $target.Name + '.exe')
  try {
    $regDir = (Get-ItemProperty ('HKCU:\Software\' + $target.Name) -Name InstallDir -ErrorAction Stop).InstallDir
    if ($regDir -and (Test-Path (Join-Path $regDir ($target.Name + '.exe')))) {
      $exe = Join-Path $regDir ($target.Name + '.exe')
    }
  } catch { }

  if (Test-Path $exe) {
    $launch = Ask-Fa ("انجام شد 🌹 داده پاک شد و پشتیبان روی دسکتاپ است.`r`n`r`n" +
      "برنامه را همین حالا باز کنم تا ثبت‌نام تازه را انجام دهید؟`r`n" +
      "(نام فروشگاه، نام مدیر، ایمیل یا موبایل و رمز تازه می‌خواهد.)") 'YesNo'
    if ($launch -eq 'Yes') { Start-Process -FilePath $exe }
  } else {
    Show-Fa ("انجام شد 🌹 داده پاک شد و پشتیبان روی دسکتاپ است.`r`n" +
      "برنامه را خودتان باز کنید؛ صفحه ثبت‌نام تازه می‌آید.") 'Information'
  }
  exit 0
}
catch {
  Show-Fa ("خطا: " + $_.Exception.Message + "`r`n" +
    "اگر پشتیبانی روی دسکتاپ ساخته شده، داده قدیمی داخل همان است.") 'Error'
  exit 1
}
