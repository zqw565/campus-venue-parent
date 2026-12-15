param(
    [string]$ReportPath = "",
    [string]$UpdateDataPath = "$PSScriptRoot\zentao-report-update.json",
    [string]$ScreenshotDir = ""
)

$ErrorActionPreference = "Stop"
$utf8 = [System.Text.Encoding]::UTF8
$workspaceRoot = Split-Path -Parent $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($ReportPath)) {
    $ReportPath = (Get-ChildItem -LiteralPath $workspaceRoot -Filter "*.docx" |
        Sort-Object Length -Descending |
        Select-Object -First 1).FullName
}
if ([string]::IsNullOrWhiteSpace($ScreenshotDir)) {
    $ScreenshotDir = Join-Path $workspaceRoot "report-assets\screenshots"
}
if (-not (Test-Path -LiteralPath $ReportPath)) {
    throw "Report not found: $ReportPath"
}
if (-not (Test-Path -LiteralPath $UpdateDataPath)) {
    throw "Update data not found: $UpdateDataPath"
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

    if ($kind -eq "heading") {
        $range.Font.Name = "Times New Roman"
        $range.Font.NameFarEast = "SimSun"
        $range.Font.NameOther = "Times New Roman"
        $range.Font.Size = 16
        $range.Font.Bold = 1
        $range.ParagraphFormat.Alignment = 0
        $range.ParagraphFormat.SpaceAfter = 10
        $range.ParagraphFormat.LineSpacingRule = 1
    } elseif ($kind -eq "subheading") {
        $range.Font.Name = "Times New Roman"
        $range.Font.NameFarEast = "SimSun"
        $range.Font.NameOther = "Times New Roman"
        $range.Font.Size = 12
        $range.Font.Bold = 1
        $range.ParagraphFormat.Alignment = 0
        $range.ParagraphFormat.SpaceBefore = 10
        $range.ParagraphFormat.SpaceAfter = 4
        $range.ParagraphFormat.LineSpacingRule = 0
    } elseif ($kind -eq "caption") {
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
        $current = $paragraph.Range.Text.Trim()
        if ($current -eq $target) {
            return [pscustomobject]@{ index = $i; paragraph = $paragraph }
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

function Add-FormattedParagraph($doc, [int]$position, [string]$text, [string]$kind) {
    $range = $doc.Range($position, $position)
    $range.InsertBefore((Convert-ToWordText $text) + "`r")
    $end = $range.End
    $formatted = $doc.Range($position, $end)
    Format-Range $formatted $kind
    return $end
}

function Add-ScreenshotImage($doc, [int]$position, [string]$imagePath) {
    if (-not (Test-Path -LiteralPath $imagePath)) {
        throw "Screenshot not found: $imagePath"
    }
    $target = $doc.Range($position, $position)
    $shape = $doc.InlineShapes.AddPicture($imagePath, $false, $true, $target)
    $ratio = $shape.Height / $shape.Width
    $width = 430
    $height = $width * $ratio
    if ($height -gt 300) {
        $height = 300
        $width = $height / $ratio
    }
    $shape.LockAspectRatio = 0
    $shape.Width = $width
    $shape.Height = $height
    $shape.Range.ParagraphFormat.Alignment = 1
    $shape.Range.ParagraphFormat.FirstLineIndent = 0
    $shape.Range.ParagraphFormat.SpaceBefore = 4
    $shape.Range.ParagraphFormat.SpaceAfter = 0
    $afterPosition = $shape.Range.End
    $after = $doc.Range($afterPosition, $afterPosition)
    $after.InsertAfter("`r")
    return $after.End
}

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $null

try {
    $doc = $word.Documents.Open($ReportPath, $false, $false)
    if ($doc.Content.Text.Contains([string]$data.appendixTitle)) {
        throw "Appendix C already exists; refusing to append it twice."
    }

    $sectionHeading = Find-ExactParagraph $doc ([string]$data.sectionHeading)
    if (-not $sectionHeading) {
        throw "Section heading not found: $($data.sectionHeading)"
    }
    $nextParagraph = $doc.Paragraphs.Item($sectionHeading.index + 1)
    if ($nextParagraph.Range.Text.Trim() -ne "") {
        throw "Expected an empty paragraph after section heading."
    }
    Set-ParagraphText $doc $nextParagraph ([string]$data.sectionIntro) "body"

    foreach ($replacement in $data.replacements) {
        $found = Find-ExactParagraph $doc ([string]$replacement.oldText)
        if (-not $found) {
            throw "Replacement target paragraph not found: $($replacement.oldText)"
        }
        Set-ParagraphText $doc $found.paragraph ([string]$replacement.newText) "body"
    }

    $defectTable = $doc.Tables.Item(18)
    for ($rowIndex = 0; $rowIndex -lt $data.table18Rows.Count; $rowIndex++) {
        $rowValues = $data.table18Rows[$rowIndex]
        for ($colIndex = 0; $colIndex -lt $rowValues.Count; $colIndex++) {
            Set-CellData $defectTable ($rowIndex + 2) ($colIndex + 1) ([string]$rowValues[$colIndex]) 8.0
        }
    }
    Set-CellData $defectTable 6 1 ([string]$data.figureCaption) 9.0

    $checklistTable = $doc.Tables.Item(27)
    Set-CellData $checklistTable 5 3 ([string]$data.checklistValue) 8.3

    $doc.Content.InsertParagraphAfter()
    $lastParagraph = $doc.Paragraphs.Item($doc.Paragraphs.Count)
    $position = $lastParagraph.Range.Start

    $pageBreak = $doc.Range($position, $position)
    $pageBreak.InsertBreak(7)
    $position = $position + 1

    $position = Add-FormattedParagraph $doc $position ([string]$data.appendixTitle) "heading"
    $position = Add-FormattedParagraph $doc $position ([string]$data.appendixIntro) "body"

    foreach ($section in $data.appendixSections) {
        $position = Add-FormattedParagraph $doc $position ([string]$section.heading) "subheading"
        $position = Add-ScreenshotImage $doc $position (Join-Path $ScreenshotDir ([string]$section.file))
        $position = Add-FormattedParagraph $doc $position ([string]$section.caption) "caption"
    }

    $position = Add-FormattedParagraph $doc $position ([string]$data.appendixClosing) "body"

    try { $doc.Fields.Update() | Out-Null } catch {}
    $doc.Repaginate()
    $doc.Save()

    "ZENTAO_REPORT_UPDATED pages=$($doc.ComputeStatistics(2)) tables=$($doc.Tables.Count) shapes=$($doc.InlineShapes.Count) report=$ReportPath"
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
