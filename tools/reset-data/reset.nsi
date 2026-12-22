Unicode True
RequestExecutionLevel user
SetCompressor /SOLID lzma
Name "Molido Store Data Reset"
OutFile "molido-store-reset-data.exe"
BrandingText "MOLIDO Store - Full Data Reset"
VIProductVersion "2.17.0.1"
VIAddVersionKey "ProductName" "Molido Store Data Reset"
VIAddVersionKey "FileDescription" "MOLIDO Store full local data reset with backup first"
VIAddVersionKey "FileVersion" "2.17.0-reset1"
VIAddVersionKey "CompanyName" "MOLIDO"
!include "MUI2.nsh"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "بازنشانی کامل داده مولیدو فروشگاه"
!define MUI_WELCOMEPAGE_TEXT "این ابزار داده محلی مولیدو فروشگاه را روی همین کامپیوتر کامل پاک می‌کند تا ثبت‌نام از اول انجام شود.$\r$\n$\r$\n• اول از همه داده روی دسکتاپ پشتیبان گرفته و بررسی می‌شود؛ اگر پشتیبان کامل نباشد، هیچ‌چیز حذف نمی‌شود.$\r$\n• خود برنامه حذف نمی‌شود؛ اجرای بعدی مثل نصب تازه و صفحه ثبت‌نام می‌آید.$\r$\n• فقط روی همان کامپیوتر و با همان کاربر ویندوز اجرا شود.$\r$\n• اینترنت لازم نیست و هیچ داده‌ای جایی فرستاده نمی‌شود."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Farsi"
Section "Reset"
  InitPluginsDir
  SetOutPath "$PLUGINSDIR\MolidoReset"
  File "reset.ps1"
  DetailPrint "Running full data reset with backup..."
  ExecWait 'powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "$PLUGINSDIR\MolidoReset\reset.ps1"' $0
  DetailPrint "Reset exit code: $0"
SectionEnd
