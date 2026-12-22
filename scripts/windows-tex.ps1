# Install an isolated, matching TeX Live snapshot on a standard GitHub runner.
# No global PATH edits, admin install, or modification of an existing TeX tree.
$ErrorActionPreference = 'Stop'
if (-not $IsWindows -or -not $env:RUNNER_TEMP -or -not $env:GITHUB_PATH) {
    throw 'This installer is only intended for Windows CI.'
}
$stage = Join-Path $env:RUNNER_TEMP 'gb7714-texlive-2025'
New-Item -ItemType Directory -Path $stage | Out-Null
$bundle = Join-Path $stage 'tinytex.zip'
$url = 'https://github.com/rstudio/tinytex-releases/releases/download/v2026.02/TinyTeX-1-v2026.02.zip'
curl.exe -fsSL --retry 3 -o $bundle $url
if ($LASTEXITCODE -ne 0) { throw 'TinyTeX download failed' }
if ((Get-FileHash $bundle -Algorithm SHA256).Hash -ne 'c41d032fd3f3d88de1d1dc9cb7776c7463f6cfb1aa2b250db9328ec978fcecf7') {
    throw 'TinyTeX digest mismatch'
}
7z x -y -bso0 "-o$stage" $bundle
if ($LASTEXITCODE -ne 0) { throw 'TinyTeX extraction failed' }
$tex = @(Get-ChildItem $stage -Recurse -Filter pdflatex.exe -File)
if ($tex.Count -ne 1) { throw 'Could not identify one portable pdfLaTeX' }
$bin = $tex[0].DirectoryName
$env:PATH = "$bin;$env:PATH"
$repo = 'https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/2025/tlnet-final'
$packages = @(
    'wintools.windows', 'xetex', 'ctex', 'xecjk', 'zhnumber', 'fandol', 'lm', 'lm-math',
    'unicode-math', 'fancyhdr', 'bigfoot', 'footmisc', 'ntheorem', 'caption', 'natbib',
    'notoccite', 'biber', 'biblatex', 'thuthesis', 'fduthesis', 'titlesec', 'environ',
    'trimspaces', 'ulem', 'booktabs', 'enumitem', 'filehook', 'bibunits', 'pdfpages',
    'pdflscape', 'soul', 'geometry', 'hyperref', 'xcolor', 'amsmath'
)
$tlmgr = Join-Path $bin 'tlmgr.bat'
& $tlmgr --version
if ($LASTEXITCODE -ne 0) { throw 'Cannot run the portable TeX Live manager' }
$log = Join-Path $stage 'install.log'
& $tlmgr --repository $repo install @packages 2>&1 | Tee-Object -FilePath $log
if ($LASTEXITCODE -ne 0) {
    $tail = (Get-Content -Tail 12 $log) -join ' '
    throw "TeX Live 2025 installation failed. $tail"
}
foreach ($tool in 'pdflatex','xelatex','biber','pdftotext') {
    if ((Get-Command "$tool.exe").Source -ne (Join-Path $bin "$tool.exe")) {
        throw "Expected the portable $tool executable"
    }
}
$bin | Out-File $env:GITHUB_PATH -Encoding utf8 -Append

# The bundled Windows pdftotext can return ASCII only for CJK PDFs.
# Use a checksummed native PDFium wheel isolated in the temporary tree.
$wheel = Join-Path $stage 'pdfium.txt'
'pypdfium2==5.13.0 --hash=sha256:47dcca2a8d507b5fd24f94c3c9d48fb379430f097bc20f01beff6c963ffbcedb' | Set-Content -Encoding ascii $wheel
$lib = Join-Path $stage 'pdfium'
python -m pip install --no-deps --only-binary=:all: --require-hashes --target $lib -r $wheel
if ($LASTEXITCODE -ne 0) { throw 'PDFium installation failed' }
"GB7714_PDFIUM=$lib" | Out-File $env:GITHUB_ENV -Encoding utf8 -Append
