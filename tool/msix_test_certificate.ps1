# Creates the self-signed certificate that signs test MSIX packages of Centsy
# on this computer (M7.6, ADR-067). Store packages don't use it: the
# Microsoft Store signs those.
#
# Run once, in PowerShell as administrator (trusting the certificate needs
# it). Running it again replaces the certificate (a forgotten password):
#   powershell -ExecutionPolicy Bypass -File tool/msix_test_certificate.ps1
#
# It writes %USERPROFILE%\keys\centsy-msix-test.pfx (outside the repo, with a
# password you choose) and trusts its public half on this computer only
# (Local Machine > Trusted People). Its subject is msix_config: publisher
# from pubspec.yaml (Partner Center's publisher), which signing requires.
$ErrorActionPreference = 'Stop'

$match = Select-String -Path (Join-Path $PSScriptRoot '..\pubspec.yaml') `
  -Pattern '^\s*publisher:\s*(CN=\S+)\s*$'
if (-not $match) { throw 'No msix_config: publisher in pubspec.yaml.' }
$subject = $match.Matches[0].Groups[1].Value
$keys = Join-Path $env:USERPROFILE 'keys'
$pfx = Join-Path $keys 'centsy-msix-test.pfx'

$admin = ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
  throw 'Run this in PowerShell as administrator: trusting the certificate needs it.'
}
function ConvertTo-Plain([Security.SecureString]$s) {
  [Runtime.InteropServices.Marshal]::PtrToStringBSTR(
    [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
}
$password = Read-Host -AsSecureString 'Choose a password for the test certificate'
$again = Read-Host -AsSecureString 'Type it again'
if ((ConvertTo-Plain $password) -cne (ConvertTo-Plain $again)) {
  throw 'The two passwords differ. Nothing was changed; run it again.'
}
if ((ConvertTo-Plain $password).Length -lt 6) {
  throw 'Use at least 6 characters. Nothing was changed; run it again.'
}

# Making a new one replaces the old: its file, and its trust on this computer.
if (Test-Path $pfx) { Remove-Item $pfx }
Get-ChildItem 'Cert:\LocalMachine\TrustedPeople' |
  Where-Object { $_.Subject -eq $subject } |
  Remove-Item

New-Item -ItemType Directory -Force $keys | Out-Null
# Code signing (EKU 1.3.6.1.5.5.7.3.3), not a CA (basic constraints empty).
$cert = New-SelfSignedCertificate -Type Custom -Subject $subject `
  -KeyUsage DigitalSignature -FriendlyName 'Centsy MSIX test' `
  -CertStoreLocation 'Cert:\CurrentUser\My' `
  -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}') `
  -NotAfter (Get-Date).AddYears(2)

Export-PfxCertificate -Cert $cert -FilePath $pfx -Password $password | Out-Null

$cer = Join-Path $env:TEMP 'centsy-msix-test.cer'
Export-Certificate -Cert $cert -FilePath $cer | Out-Null
Import-Certificate -FilePath $cer `
  -CertStoreLocation 'Cert:\LocalMachine\TrustedPeople' | Out-Null
Remove-Item $cer
# The .pfx holds the private key now; the personal store needn't.
Remove-Item "Cert:\CurrentUser\My\$($cert.Thumbprint)"

Write-Host "Created $pfx ($subject, thumbprint $($cert.Thumbprint))."
Write-Host 'Trusted on this computer (Local Machine > Trusted People).'
