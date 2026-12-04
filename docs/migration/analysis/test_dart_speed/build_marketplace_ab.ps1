param(
    [Parameter(Mandatory)]
    [string]$Repository,
    [string]$FlutterPath = 'flutter',
    [switch]$PrepareOnly
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = (Resolve-Path -LiteralPath $Repository).ProviderPath
$gitRoot = $repositoryRoot.Replace('\', '/')
$sourceApp = Join-Path $repositoryRoot 'pokemon_card_vault'
$baseCommit = 'c7e4289434b721114e84a218811ca23bfc4cc9e1'
$benchmarkRoot = Join-Path $sourceApp 'build/obsidian/performance/rust-suggestion-android'
New-Item -ItemType Directory -Path $benchmarkRoot -Force | Out-Null
$checkout = Join-Path $benchmarkRoot ('ab-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $checkout | Out-Null
$app = Join-Path $checkout 'pokemon_card_vault'
$archive = Join-Path $checkout 'appmobile.tar'

function Set-ExactText($relativePath, $oldText, $newText) {
    $path = Join-Path $app $relativePath
    $content = [IO.File]::ReadAllText($path)
    if ([regex]::Matches($content, [regex]::Escape($oldText)).Count -ne 1) {
        throw "Unexpected source in $relativePath"
    }
    [IO.File]::WriteAllText($path, $content.Replace($oldText, $newText), [Text.UTF8Encoding]::new($false))
}

git -c "safe.directory=$gitRoot" -c core.autocrlf=false -C $gitRoot archive "--output=$archive" $baseCommit '--' pokemon_card_vault
if ($LASTEXITCODE) { throw "AppMobile commit $baseCommit is required in the local repository." }
tar -xf $archive -C $checkout
if ($LASTEXITCODE) { throw 'Could not extract the benchmark base.' }
Remove-Item -LiteralPath $archive

# Give git apply its own repository root inside the generated checkout.
git -C $checkout init --quiet
if ($LASTEXITCODE) { throw 'Could not initialize the isolated checkout.' }
$patch = Join-Path $PSScriptRoot 'integration.patch'
git -c core.autocrlf=false -C $checkout apply --check $patch
if ($LASTEXITCODE) { throw 'The benchmark patch does not match the pinned AppMobile source.' }
git -c core.autocrlf=false -C $checkout apply $patch
if ($LASTEXITCODE) { throw 'Could not apply the benchmark patch.' }

Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'marketplace_rank_benchmark.dart') -Destination (
    Join-Path $app 'lib/rebuild/presentation/marketplace/component/marketplace_rank_benchmark.dart'
)
Copy-Item -LiteralPath (Join-Path $app 'lib/rebuild/packages/pokoin_suggest/test/golden/queries.json') -Destination (
    Join-Path $app 'assets/suggest/market-benchmark-queries.json'
)

$lf = [string][char]10
Set-ExactText 'pubspec.yaml' '    - assets/suggest/dictionary.pkd1' (
    '    - assets/suggest/dictionary.pkd1' + $lf + '    - assets/suggest/market-benchmark-queries.json'
)
Set-ExactText 'android/app/build.gradle' 'applicationId = "com.vitologic.pokoin"' (
    'applicationId = "com.vitologic.pokoin.rankmarket"'
)
Set-ExactText 'android/app/src/main/AndroidManifest.xml' 'android:label="Pokoin"' (
    'android:label="Pokoin A/B Marketplace"'
)
$onConfigure = '        super.configureFlutterEngine(flutterEngine)'
Set-ExactText 'android/app/src/main/kotlin/com/vitologic/pokoin/MainActivity.kt' $onConfigure (
    $onConfigure + $lf + '        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)'
)

$googleServicesPath = Join-Path $app 'android/app/google-services.json'
$googleServices = Get-Content -Raw -LiteralPath $googleServicesPath | ConvertFrom-Json
$clients = @($googleServices.client | Where-Object {
    $_.client_info.android_client_info.package_name -eq 'com.vitologic.pokoin'
})
if ($clients.Count -ne 1) { throw 'Unexpected Android client in google-services.json.' }
$clients[0].client_info.android_client_info.package_name = 'com.vitologic.pokoin.rankmarket'
[IO.File]::WriteAllText($googleServicesPath, (ConvertTo-Json -InputObject $googleServices -Depth 30),
    [Text.UTF8Encoding]::new($false))

foreach ($directory in @('models', 'milo_cnn_index')) {
    $source = Join-Path $sourceApp "assets/$directory"
    if (!(Test-Path -LiteralPath $source -PathType Container)) {
        throw "The full Marketplace build requires existing scanner assets in $source."
    }
    Copy-Item -LiteralPath $source -Destination (Join-Path $app 'assets') -Recurse
}

Write-Output "Prepared benchmark source: $app"
if ($PrepareOnly) { return }

Push-Location -LiteralPath $app
try {
    & $FlutterPath --suppress-analytics build apk --profile --target-platform android-arm64 `
        --target lib/rebuild/main_mobile_prototype.dart --dart-define=POKOIN_MARKET_AB=true
    if ($LASTEXITCODE) { throw 'Marketplace benchmark build failed.' }
} finally {
    Pop-Location
}
Write-Output "Benchmark APK: $(Join-Path $app 'build/app/outputs/flutter-apk/app-profile.apk')"
