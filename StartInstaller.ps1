$ErrorActionPreference='Stop'
try {
 $shell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
 $installer=Join-Path $PSScriptRoot 'InstallMMT.ps1'
 Start-Process -FilePath $shell -Verb RunAs -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "'+$installer+'"')
} catch { Add-Type -AssemblyName System.Windows.Forms; [void][Windows.Forms.MessageBox]::Show($_.Exception.Message,'MMT Menu installation') }
