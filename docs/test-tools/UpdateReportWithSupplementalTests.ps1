param(
    [string]$ReportPath = "",
    [string]$UpdateDataPath = "$PSScriptRoot\supplemental-report-update.json",
    [string]$AssetsDir = ""
)

$ErrorActionPreference = "Stop"
$utf8 = [System.Text.Encoding]::UTF8
$workspaceRoot = Split-Path -Parent $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($ReportPath)) {
    $ReportPath = (Get-ChildItem -LiteralPath $workspaceRoot -Filter "*.docx" |
        Sort-Object Length -Descending |
        Select-Object -First 1).FullName
}
if ([string]::IsNullOrWhiteSpace($AssetsDir)) {
    $AssetsDir = Join-Path $workspaceRoot "report-assets"
}
if (-not (Test-Path -LiteralPath $ReportPath)) {
    throw "Report not found: $ReportPath"
}
if (-not (Test-Path -LiteralPath $UpdateDataPath)) {
    throw "Update data not found: $UpdateDataPath"
}
if (-not (Test-Path -LiteralPath $AssetsDir)) {
    throw "Assets directory not found: $AssetsDir"
}

$data = [System.IO.File]::ReadAllText($UpdateDataPath, $utf8) | ConvertFrom-Json

function Convert-ToWordText([string]$text) {
    if ($null -eq $text) { return "" }
    return $text.Replace("`r`n", "`r").Replace("`n", "`r")
}

function Format-Range($range, [string]$kind) {
    $range.Font.Color = 0
    $range.Font.Italic = 0
    $range.ParagraphFormat.SpaceBefore = 0
    $range.ParagraphFormat.SpaceAfter = 0
    $range.ParagraphFormat.FirstLineIndent = 0
    $range.ParagraphFormat.LeftIndent = 0
    $range.ParagraphFormat.RightIndent = 0

    if ($kind -eq "caption") {
        $range.Font.Name = "Times New Roman"
        $range.Font.NameFarEast = "SimSun"
        $range.Font.NameOther = "Times New Roman"
        $range.Font.Size = 9
        $range.Font.Bold = 0
        $range.ParagraphFormat.Alignment = 1
        $range.ParagraphFormat.SpaceBefore = 2
        $range.ParagraphFormat.SpaceAfter = 10
        $range.ParagraphFormat.LineSpacingRule = 0
    } else {
        $range.Font.Name = "Times New Roman"
        $range.Font.NameFarEast = "SimSun"
        $range.Font.NameOther = "Times New Roman"
        $range.Font.Size = 10.5
        $range.Font.Bold = 0
        $range.ParagraphFormat.Alignment = 3
        $range.ParagraphFormat.FirstLineIndent = 21
        $range.ParagraphFormat.SpaceAfter = 4
        $range.ParagraphFormat.LineSpacingRule = 1
    }
}

function Set-ParagraphText($doc, $paragraph, [string]$text, [string]$kind) {
    $range = $paragraph.Range.Duplicate
    if ($range.End -gt $range.Start) {
        $range.End = $range.End - 1
    }
    $start = $range.Start
    $range.Text = Convert-ToWordText $text
    $end = $range.End
    $formatted = $doc.Range($start, $end)
    Format-Range $formatted $kind
}

function Find-ExactParagraph($doc, [string]$text) {
    $target = $text.Trim()
    for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
        $paragraph = $doc.Paragraphs.Item($i)
        if ($paragraph.Range.Text.Trim() -eq $target) {
            return $paragraph
        }
    }
    return $null
}

function Set-CellData($table, [int]$row, [int]$col, [string]$text, [double]$fontSize = 8.0) {
    $cell = $table.Cell($row, $col)
    $cell.Range.Text = Convert-ToWordText $text
    $range = $cell.Range
    $range.Font.Name = "Times New Roman"
    $range.Font.NameAscii = "Times New Roman"
    $range.Font.NameFarEast = "SimSun"
    $range.Font.NameOther = "Times New Roman"
    $range.Font.Size = $fontSize
    $range.Font.Color = 0
    $range.Font.Bold = 0
    $range.Font.Italic = 0
    $range.ParagraphFormat.Alignment = 0
    $range.ParagraphFormat.SpaceBefore = 0
    $range.ParagraphFormat.SpaceAfter = 0
    $range.ParagraphFormat.LineSpacingRule = 0
    $range.ParagraphFormat.FirstLineIndent = 0
    $table.Rows.Item($row).HeightRule = 0
}

function Resize-InlineShape($shape, [double]$maxWidth, [double]$maxHeight) {
    $ratio = $shape.Height / $shape.Width
    $width = $maxWidth
    $height = $width * $ratio
    if ($height -gt $maxHeight) {
        $height = $maxHeight
        $width = $height / $ratio
    }
    $shape.LockAspectRatio = 0
    $shape.Width = $width
    $shape.Height = $height
    $shape.Range.ParagraphFormat.Alignment = 1
    $shape.Range.ParagraphFormat.FirstLineIndent = 0
}

function Replace-ImageInRange($doc, $rangeWithShape, [string]$imagePath, [double]$maxWidth, [double]$maxHeight) {
    if (-not (Test-Path -LiteralPath $imagePath)) {
        throw "Image not found: $imagePath"
    }
    $oldShape = $rangeWithShape.InlineShapes.Item(1)
    $targetRange = $oldShape.Range.Duplicate
    $targetRange.Collapse(1)
    $oldShape.Delete()
    $newShape = $doc.InlineShapes.AddPicture($imagePath, $false, $true, $targetRange)
    Resize-InlineShape $newShape $maxWidth $maxHeight
}

function Find-PrecedingImageParagraph($doc, [string]$captionPrefix) {
    for ($i = 1; $i -le $doc.Paragraphs.Count; $i++) {
        $paragraph = $doc.Paragraphs.Item($i)
        if ($paragraph.Range.Text.Trim().StartsWith($captionPrefix)) {
            for ($j = $i - 1; $j -ge [Math]::Max(1, $i - 4); $j--) {
                $candidate = $doc.Paragraphs.Item($j)
                if ($candidate.Range.InlineShapes.Count -gt 0) {
                    return $candidate
                }
            }
        }
    }
    return $null
}

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $null

try {
    $doc = $word.Documents.Open($ReportPath, $false, $false)

    foreach ($replacement in $data.paragraphReplacements) {
        $paragraph = Find-ExactParagraph $doc ([string]$replacement.oldText)
        if (-not $paragraph) {
            throw "Paragraph not found: $($replacement.oldText)"
        }
        Set-ParagraphText $doc $paragraph ([string]$replacement.newText) ([string]$replacement.kind)
    }

    $table18 = $doc.Tables.Item(18)
    Set-CellData $table18 3 5 ([string]$data.table18Row3Col5) 8.0

    $table24 = $doc.Tables.Item(24)
    $requiredRows = 1 + $data.table24Rows.Count
    while ($table24.Rows.Count -lt $requiredRows) {
        $table24.Rows.Add() | Out-Null
    }
    for ($rowIndex = 0; $rowIndex -lt $data.table24Rows.Count; $rowIndex++) {
        $values = $data.table24Rows[$rowIndex]
        for ($colIndex = 0; $colIndex -lt $values.Count; $colIndex++) {
            Set-CellData $table24 ($rowIndex + 2) ($colIndex + 1) ([string]$values[$colIndex]) 8.5
        }
    }

    foreach ($imageUpdate in $data.images) {
        $imagePath = Join-Path $AssetsDir ([string]$imageUpdate.file)
        if ($imageUpdate.kind -eq "table") {
            $cell = $doc.Tables.Item([int]$imageUpdate.tableIndex).Cell(1, 1)
            Replace-ImageInRange $doc $cell.Range $imagePath ([double]$imageUpdate.maxWidth) ([double]$imageUpdate.maxHeight)
        } else {
            $paragraph = Find-PrecedingImageParagraph $doc ([string]$imageUpdate.captionPrefix)
            if (-not $paragraph) {
                throw "Image paragraph not found for caption prefix: $($imageUpdate.captionPrefix)"
            }
            Replace-ImageInRange $doc $paragraph.Range $imagePath ([double]$imageUpdate.maxWidth) ([double]$imageUpdate.maxHeight)
        }
    }

    try { $doc.Fields.Update() | Out-Null } catch {}
    $doc.Repaginate()
    $doc.Save()
    "SUPPLEMENTAL_REPORT_UPDATED pages=$($doc.ComputeStatistics(2)) images=$($doc.InlineShapes.Count) tables=$($doc.Tables.Count) report=$ReportPath"
} finally {
    if ($null -ne $doc) {
        try { $doc.Close($false) | Out-Null } catch {}
        [System.Runtime.InteropServices.Marshal]::ReleaseComObject($doc) | Out-Null
    }
    $word.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
}
