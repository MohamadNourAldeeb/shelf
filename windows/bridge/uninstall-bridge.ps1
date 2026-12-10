foreach ($key in @(
  'HKCU:\Software\Google\Chrome\NativeMessagingHosts\app.shelf.bridge',
  'HKCU:\Software\Microsoft\Edge\NativeMessagingHosts\app.shelf.bridge')) {
  Remove-Item -Path $key -Force -ErrorAction SilentlyContinue
}
