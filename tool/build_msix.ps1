# Builds Centsy's Windows MSIX package (M7.6, ADR-067).
#
#   # A test package, signed with the local test certificate
#   # (tool/msix_test_certificate.ps1), to install on this computer:
#   powershell -ExecutionPolicy Bypass -File tool/build_msix.ps1 -Test
#
#   # The Microsoft Store upload, unsigned (the Store signs it); needs the
#   # Partner Center identity in pubspec.yaml's msix_config (it is there):
#   powershell -ExecutionPolicy Bypass -File tool/build_msix.ps1 -Store `
#     -DartDefine 'CENTSY_SUPABASE_URL=https://<project>.supabase.co', `
#                 'CENTSY_SUPABASE_ANON_KEY=<anon key>', `
#                 'CENTSY_ENTITLEMENT_KEYS=prod-2026-12:S4NZSLKIIdEop4oanrgoxVGRMJn7CcdcwJaDNfQuN9k', `
#                 'CENTSY_ENFORCE_LIMITS=true'
#
# Either way the app is a release build with Dart obfuscation; the symbols
# for reading stack traces go to build/symbols/windows (keep them with the
# release, not in git). The package is written to build/msix/.
param(
  [switch]$Test,
  [switch]$Store,
  [string[]]$DartDefine = @(),
  [string]$CertificatePath = (Join-Path $env:USERPROFILE 'keys\centsy-msix-test.pfx')
)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

if ($Test -eq $Store) { throw 'Pass exactly one of -Test or -Store.' }

if ($Store) {
  # Partner Center publishers are CN=<GUID>; anything else is not the
  # Store identity.
  if (-not (Select-String -Path pubspec.yaml -Quiet `
      -Pattern '^\s*publisher:\s*CN=[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}\s*$')) {
    throw ('msix_config: publisher is not a Partner Center publisher ' +
      '(CN=<GUID>). Put the Product identity values in pubspec.yaml first.')
  }
} elseif (-not (Test-Path $CertificatePath)) {
  throw ("No test certificate at $CertificatePath. Create it with " +
    'tool/msix_test_certificate.ps1 (as administrator).')
}

$build = @('build', 'windows', '--release', '--obfuscate',
  '--split-debug-info=build/symbols/windows')
foreach ($d in $DartDefine) { $build += "--dart-define=$d" }
flutter @build
if ($LASTEXITCODE -ne 0) { throw 'flutter build windows failed.' }

$create = @('run', 'msix:create', '--build-windows', 'false',
  '--output-path', 'build/msix', '--output-name', 'centsy')
if ($Store) {
  $create += '--store'
} else {
  $secure = Read-Host -AsSecureString 'Test certificate password'
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR(
    [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
  $create += @('--certificate-path', $CertificatePath,
    '--certificate-password', $plain)
}
dart @create
if ($LASTEXITCODE -ne 0) { throw 'msix:create failed.' }

Write-Host 'Package: build/msix/centsy.msix'
