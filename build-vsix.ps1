# Builds <name>-<version>.vsix without vsce (a .vsix is a zip with a manifest).
# Usage: .\build-vsix.ps1   ->  produces drift-beacon-<version>.vsix next to this script.
$ErrorActionPreference = 'Stop'
$root  = $PSScriptRoot
$pkg   = Get-Content -Raw (Join-Path $root 'package.json') | ConvertFrom-Json
$out   = Join-Path $root "$($pkg.name)-$($pkg.version).vsix"
$stage = Join-Path ([IO.Path]::GetTempPath()) "vsix-$($pkg.name)-$([guid]::NewGuid())"
$repo  = $pkg.repository.url
function Esc([string]$s) { [Security.SecurityElement]::Escape($s) }

New-Item -ItemType Directory -Force (Join-Path $stage 'extension\themes'), (Join-Path $stage 'extension\images') | Out-Null
foreach ($f in 'package.json','README.md','CHANGELOG.md') { Copy-Item (Join-Path $root $f) (Join-Path $stage "extension\$f") }
Copy-Item (Join-Path $root 'LICENSE') (Join-Path $stage 'extension\LICENSE.txt')  # vsce packages the license as LICENSE.txt
Copy-Item (Join-Path $root 'themes\*.json') (Join-Path $stage 'extension\themes')
Copy-Item (Join-Path $root $pkg.icon) (Join-Path $stage "extension\$($pkg.icon)")

$types = @'
<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension=".json" ContentType="application/json"/>
  <Default Extension=".md" ContentType="text/markdown"/>
  <Default Extension=".png" ContentType="image/png"/>
  <Default Extension=".txt" ContentType="text/plain"/>
  <Default Extension=".vsixmanifest" ContentType="text/xml"/>
</Types>
'@
[IO.File]::WriteAllText((Join-Path $stage '[Content_Types].xml'), $types)

$tags = (@($pkg.keywords) + 'theme','color-theme') -join ','
$manifest = @"
<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011" xmlns:d="http://schemas.microsoft.com/developer/vsx-schema-design/2011">
  <Metadata>
    <Identity Language="en-US" Id="$($pkg.name)" Version="$($pkg.version)" Publisher="$($pkg.publisher)" />
    <DisplayName>$(Esc $pkg.displayName)</DisplayName>
    <Description xml:space="preserve">$(Esc $pkg.description)</Description>
    <Tags>$(Esc $tags)</Tags>
    <Categories>Themes</Categories>
    <GalleryFlags>Public</GalleryFlags>
    <Properties>
      <Property Id="Microsoft.VisualStudio.Code.Engine" Value="$($pkg.engines.vscode)" />
      <Property Id="Microsoft.VisualStudio.Code.ExtensionDependencies" Value="" />
      <Property Id="Microsoft.VisualStudio.Code.ExtensionPack" Value="" />
      <Property Id="Microsoft.VisualStudio.Code.ExtensionKind" Value="ui,workspace" />
      <Property Id="Microsoft.VisualStudio.Code.LocalizedLanguages" Value="" />
      <Property Id="Microsoft.VisualStudio.Code.EnabledApiProposals" Value="" />
      <Property Id="Microsoft.VisualStudio.Code.ExecutesCode" Value="false" />
      <Property Id="Microsoft.VisualStudio.Code.PreRelease" Value="false" />
      <Property Id="Microsoft.VisualStudio.Services.Links.Source" Value="$repo" />
      <Property Id="Microsoft.VisualStudio.Services.Links.Getstarted" Value="$repo" />
      <Property Id="Microsoft.VisualStudio.Services.Links.GitHub" Value="$repo" />
      <Property Id="Microsoft.VisualStudio.Services.Links.Support" Value="$($pkg.bugs.url)" />
      <Property Id="Microsoft.VisualStudio.Services.Links.Learn" Value="$($pkg.homepage)" />
      <Property Id="Microsoft.VisualStudio.Services.Branding.Color" Value="$($pkg.galleryBanner.color)" />
      <Property Id="Microsoft.VisualStudio.Services.Branding.Theme" Value="$($pkg.galleryBanner.theme)" />
      <Property Id="Microsoft.VisualStudio.Services.GitHubFlavoredMarkdown" Value="true" />
      <Property Id="Microsoft.VisualStudio.Services.Content.Pricing" Value="Free" />
    </Properties>
    <License>extension/LICENSE.txt</License>
    <Icon>extension/$($pkg.icon)</Icon>
  </Metadata>
  <Installation>
    <InstallationTarget Id="Microsoft.VisualStudio.Code"/>
  </Installation>
  <Dependencies/>
  <Assets>
    <Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true" />
    <Asset Type="Microsoft.VisualStudio.Services.Content.Details" Path="extension/README.md" Addressable="true" />
    <Asset Type="Microsoft.VisualStudio.Services.Content.Changelog" Path="extension/CHANGELOG.md" Addressable="true" />
    <Asset Type="Microsoft.VisualStudio.Services.Content.License" Path="extension/LICENSE.txt" Addressable="true" />
    <Asset Type="Microsoft.VisualStudio.Services.Icons.Default" Path="extension/$($pkg.icon)" Addressable="true" />
  </Assets>
</PackageManifest>
"@
[IO.File]::WriteAllText((Join-Path $stage 'extension.vsixmanifest'), $manifest)

Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
if (Test-Path $out) { Remove-Item $out -Force -Confirm:$false }
$zip = [IO.Compression.ZipFile]::Open($out, 'Create')
try {
  Get-ChildItem -Recurse -File $stage | ForEach-Object {
    $rel = $_.FullName.Substring($stage.Length + 1).Replace('\', '/')
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel) | Out-Null
  }
} finally { $zip.Dispose() }
Remove-Item -Recurse -Force -Confirm:$false $stage
Write-Output "Built $out"
