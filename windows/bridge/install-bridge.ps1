# Registers shelf_bridge.exe for Chrome and Edge (current user, no admin).
# Run from the Shelf install folder, next to shelf_bridge.exe.
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$manifest = Join-Path $dir 'app.shelf.bridge.json'
@{
  name = 'app.shelf.bridge'
  description = 'Shelf bridge'
  path = (Join-Path $dir 'shelf_bridge.exe')
  type = 'stdio'
  allowed_origins = @('chrome-extension://nnfginocjclbncheddmdhkleeeeinjgo/')
} | ConvertTo-Json | ForEach-Object { [IO.File]::WriteAllText($manifest, $_, (New-Object Text.UTF8Encoding $false)) }
foreach ($key in @(
  'HKCU:\Software\Google\Chrome\NativeMessagingHosts\app.shelf.bridge',
  'HKCU:\Software\Microsoft\Edge\NativeMessagingHosts\app.shelf.bridge')) {
  New-Item -Path $key -Force | Out-Null
  Set-Item -Path $key -Value $manifest
}
Write-Host "Shelf bridge registered: $manifest"
