<#
.SYNOPSIS
  从本机已有的 CarWithin 安装包（ipa）或已解包的 .app 中提取配件认证身份三件套。

.DESCRIPTION
  CarWithin 连接车机需要一份有效的配件认证身份，包含：
    certificate.p7b / leaf.cer / private.x963
  这三份文件不随源码分发，也不应提交到任何公开仓库。
  本脚本只做本地提取与整理，不上传任何内容。

.PARAMETER IpaPath
  ipa 文件路径，或已经解包出来的 .app 目录。

.PARAMETER OutDir
  输出目录，默认 .\identity-out。

.PARAMETER ShowBase64
  额外打印 base64，便于填入 GitHub 仓库 Secret。

.EXAMPLE
  .\Tools\extract-identity.ps1 -IpaPath D:\download\CarWithin-1.0.6-unsigned.ipa

.EXAMPLE
  .\Tools\extract-identity.ps1 -IpaPath D:\download\CarWithin-1.0.6-unsigned.ipa -ShowBase64
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$IpaPath,

    [string]$OutDir = ".\identity-out",

    [switch]$ShowBase64
)

$ErrorActionPreference = "Stop"

$targets = @("certificate.p7b", "leaf.cer", "private.x963")

function Find-IdentityFiles {
    param([string]$Root)

    $found = @{}
    foreach ($name in $targets) {
        $hit = Get-ChildItem -Path $Root -Recurse -File -Filter $name -ErrorAction SilentlyContinue |
            Sort-Object Length -Descending |
            Select-Object -First 1
        if ($hit) { $found[$name] = $hit.FullName }
    }
    return $found
}

if (-not (Test-Path $IpaPath)) {
    throw "路径不存在：$IpaPath"
}

$item = Get-Item $IpaPath
$workRoot = $null
$cleanup = $false

if ($item.PSIsContainer) {
    # 传进来的是已解包的 .app 目录
    $scanRoot = $item.FullName
    Write-Host "扫描已解包目录：$scanRoot"
}
elseif ($item.Extension -ieq ".ipa") {
    $workRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("cw-identity-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $workRoot -Force | Out-Null
    $cleanup = $true
    Write-Host "解包 ipa：$($item.FullName)"
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($item.FullName, $workRoot)
    $scanRoot = $workRoot
}
else {
    throw "不支持的输入类型，需要 .ipa 文件或 .app 目录"
}

$found = Find-IdentityFiles -Root $scanRoot

$missing = $targets | Where-Object { -not $found.ContainsKey($_) }
if ($missing) {
    if ($cleanup) { Remove-Item -Recurse -Force $workRoot -ErrorAction SilentlyContinue }
    Write-Host ""
    Write-Host "以下文件没有找到：" -ForegroundColor Yellow
    $missing | ForEach-Object { Write-Host "  - $_" }
    Write-Host ""
    Write-Host "说明：只有本身就带有配件认证身份的安装包才含有这三份文件。"
    Write-Host "如果源包里没有，请换一个包含身份的包，或向有身份的人索取（注意：身份属于凭据，转发即扩散）。"
    exit 1
}

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$outFull = (Resolve-Path $OutDir).Path

Write-Host ""
Write-Host "提取结果："
foreach ($name in $targets) {
    $src = $found[$name]
    $dst = Join-Path $outFull $name
    Copy-Item -Path $src -Destination $dst -Force
    $size = (Get-Item $dst).Length
    Write-Host ("  {0,-18} {1,6} 字节  -> {2}" -f $name, $size, $dst)
}

if ($cleanup) {
    Remove-Item -Recurse -Force $workRoot -ErrorAction SilentlyContinue
}

if ($ShowBase64) {
    Write-Host ""
    Write-Host "base64（用于配置 GitHub 仓库 Secret）："
    $map = @{
        "certificate.p7b" = "BUNDLED_IDENTITY_P7B_B64"
        "leaf.cer"        = "BUNDLED_IDENTITY_CER_B64"
        "private.x963"    = "BUNDLED_IDENTITY_X963_B64"
    }
    foreach ($name in $targets) {
        $b64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes((Join-Path $outFull $name)))
        Write-Host ""
        Write-Host ("{0}  =  {1}" -f $map[$name], $b64)
    }
}

Write-Host ""
Write-Host "下一步："
Write-Host "  1) 三个文件导入 App：打开 CarWithin，在认证身份导入入口选择这三份文件；"
Write-Host "     或把三个文件放进 App 沙盒的 Documents/IdentityImport/ 后重启 App。"
Write-Host "  2) 身份材料等同凭据，不要提交到仓库、不要发到公开群组或网盘。"
Write-Host ""
Write-Host ("输出目录：{0}" -f $outFull) -ForegroundColor Green
