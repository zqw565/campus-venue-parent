param(
    [string]$Source = "D:\SpringBoot\实训\report-assets\architecture.png",
    [string]$Destination = "D:\SpringBoot\实训\campus-venue-parent\docs\test-evidence\architecture-yjx144-20261216.png"
)

Add-Type -AssemblyName System.Drawing

function New-RoundedRectPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    [void]$path.AddArc($x, $y, $d, $d, 180, 90)
    [void]$path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    [void]$path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    [void]$path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Draw-CenteredText($g, [string]$text, $font, [string]$colorHex, [float]$x, [float]$y, [float]$w, [float]$h) {
    $brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.ColorTranslator]::FromHtml($colorHex))
    $rect = New-Object System.Drawing.RectangleF -ArgumentList $x, $y, $w, $h
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = [System.Drawing.StringAlignment]::Center
    $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
    $g.DrawString($text, $font, $brush, $rect, $fmt)
    $fmt.Dispose()
    $brush.Dispose()
}

$bitmap = [System.Drawing.Bitmap]::FromFile($Source)
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

$boxPath = New-RoundedRectPath 1250 120 300 116 12
$fill = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.ColorTranslator]::FromHtml("#E2F0D9"))
$border = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.ColorTranslator]::FromHtml("#548235")), 2.5
$graphics.FillPath($fill, $boxPath)
$graphics.DrawPath($border, $boxPath)
$fill.Dispose()
$border.Dispose()
$boxPath.Dispose()

$titleFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 19, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$bodyFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 15, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
Draw-CenteredText $graphics "Nacos 2.3.2 :8848" $titleFont "#17365D" 1250 122 300 34
Draw-CenteredText $graphics "A/网关：zqw151`nB模块：yjx144`n多分组发现：启用" $bodyFont "#1F2937" 1250 154 300 76
$titleFont.Dispose()
$bodyFont.Dispose()

$graphics.Dispose()
$destinationDir = Split-Path -Parent $Destination
if (-not (Test-Path -LiteralPath $destinationDir)) {
    New-Item -ItemType Directory -Path $destinationDir -Force | Out-Null
}
$bitmap.Save($Destination, [System.Drawing.Imaging.ImageFormat]::Png)
$bitmap.Dispose()
Write-Output "Generated updated architecture image: $Destination"
