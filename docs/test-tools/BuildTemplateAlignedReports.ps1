param(
    [string]$AOutputPath = "",
    [string]$BOutputPath = ""
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing

$ProjectRoot = (Get-Location).Path
$TemplateDocx = Join-Path $ProjectRoot "docs\微服务架构系统开发综合实训_学生项目设计报告模板.docx"
$OutA = Join-Path $ProjectRoot "docs\微服务架构系统开发综合实训_学生项目设计报告_A_用户与场馆模块.docx"
$OutB = Join-Path $ProjectRoot "docs\微服务架构系统开发综合实训_学生项目设计报告_B_预约与评价统计模块.docx"
if (-not [string]::IsNullOrWhiteSpace($AOutputPath)) { $OutA = $AOutputPath }
if (-not [string]::IsNullOrWhiteSpace($BOutputPath)) { $OutB = $BOutputPath }
$AuditDir = Join-Path $ProjectRoot "docs\report-audit-20261216"
$DiagramDir = Join-Path $AuditDir "diagrams"
$SqlPath = Join-Path $ProjectRoot "sql\campus_venue_init.sql"

$Wns = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
$Rns = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
$XmlNs = "http://www.w3.org/XML/1998/namespace"

function New-WEl([string]$name) { return $global:Doc.CreateElement("w", $name, $Wns) }
function Set-WAttr($el, [string]$name, [string]$value) { [void]$el.SetAttribute($name, $Wns, [string]$value) }

function New-WRun([string]$text, [int]$size = 21, [bool]$bold = $false, [string]$font = "宋体", [bool]$highlight = $false) {
    $r = New-WEl "r"
    $rPr = New-WEl "rPr"
    $fonts = New-WEl "rFonts"
    Set-WAttr $fonts "eastAsia" $font
    Set-WAttr $fonts "ascii" "Times New Roman"
    Set-WAttr $fonts "hAnsi" "Times New Roman"
    Set-WAttr $fonts "cs" "Times New Roman"
    Set-WAttr $fonts "hint" "eastAsia"
    [void]$rPr.AppendChild($fonts)
    if ($bold) { [void]$rPr.AppendChild((New-WEl "b")) }
    if ($highlight) {
        $hl = New-WEl "highlight"
        Set-WAttr $hl "val" "yellow"
        [void]$rPr.AppendChild($hl)
    }
    if ($size -gt 0) {
        $sz = New-WEl "sz"
        Set-WAttr $sz "val" $size
        [void]$rPr.AppendChild($sz)
        $szCs = New-WEl "szCs"
        Set-WAttr $szCs "val" $size
        [void]$rPr.AppendChild($szCs)
    }
    $lang = New-WEl "lang"
    Set-WAttr $lang "eastAsia" "zh-CN"
    [void]$rPr.AppendChild($lang)
    [void]$r.AppendChild($rPr)
    $t = New-WEl "t"
    [void]$t.SetAttribute("space", $XmlNs, "preserve")
    $t.InnerText = $text
    [void]$r.AppendChild($t)
    return $r
}

function Add-Heading([string]$text, [int]$level = 1, [bool]$highlight = $false, [bool]$pageBreak = $false) {
    $styleId = "3"
    if ($level -eq 2) { $styleId = "4" }
    if ($level -eq 3) { $styleId = "5" }
    $p = New-WEl "p"
    $pPr = New-WEl "pPr"
    $ps = New-WEl "pStyle"
    Set-WAttr $ps "val" $styleId
    [void]$pPr.AppendChild($ps)
    if ($pageBreak) { [void]$pPr.AppendChild((New-WEl "pageBreakBefore")) }
    $lang = New-WEl "lang"
    Set-WAttr $lang "eastAsia" "zh-CN"
    $rPr = New-WEl "rPr"
    [void]$rPr.AppendChild($lang)
    [void]$pPr.AppendChild($rPr)
    [void]$p.AppendChild($pPr)
    [void]$p.AppendChild((New-WRun $text 0 ($level -le 2) "宋体" $highlight))
    [void]$global:Body.AppendChild($p)
}

function Add-Paragraph([string]$text, [bool]$bold = $false, [bool]$indent = $true, [string]$font = "宋体", [int]$size = 21, [bool]$center = $false) {
    $p = New-WEl "p"
    $pPr = New-WEl "pPr"
    $spacing = New-WEl "spacing"
    Set-WAttr $spacing "after" "0"
    Set-WAttr $spacing "line" "360"
    Set-WAttr $spacing "lineRule" "auto"
    [void]$pPr.AppendChild($spacing)
    if ($indent) {
        $ind = New-WEl "ind"
        Set-WAttr $ind "firstLine" "420"
        [void]$pPr.AppendChild($ind)
    }
    $jc = New-WEl "jc"
    Set-WAttr $jc "val" $(if ($center) { "center" } else { "both" })
    [void]$pPr.AppendChild($jc)
    [void]$p.AppendChild($pPr)
    [void]$p.AppendChild((New-WRun $text $size $bold $font))
    [void]$global:Body.AppendChild($p)
}

function Add-Paragraphs([string[]]$items) {
    foreach ($item in $items) { Add-Paragraph $item }
}

function Add-Table {
    param([string[]]$headers, [object[]]$rows, [int[]]$widths, [int]$fontSize = 16, [bool]$headerCenter = $true)
    $tbl = New-WEl "tbl"
    $tblPr = $global:TemplateTblPr.CloneNode($true)
    [void]$tbl.AppendChild($tblPr)
    $grid = New-WEl "tblGrid"
    foreach ($w in $widths) {
        $gc = New-WEl "gridCol"
        Set-WAttr $gc "w" $w
        [void]$grid.AppendChild($gc)
    }
    [void]$tbl.AppendChild($grid)
    $allRows = New-Object System.Collections.ArrayList
    [void]$allRows.Add($headers)
    foreach ($row in $rows) { [void]$allRows.Add($row) }
    for ($ri = 0; $ri -lt $allRows.Count; $ri++) {
        $rowData = $allRows[$ri]
        $isHeader = ($ri -eq 0)
        $tr = New-WEl "tr"
        $trPr = New-WEl "trPr"
        [void]$trPr.AppendChild((New-WEl "cantSplit"))
        if ($isHeader) {
            $h = New-WEl "trHeight"
            Set-WAttr $h "val" "351"
            [void]$trPr.AppendChild($h)
            [void]$trPr.AppendChild((New-WEl "tblHeader"))
        }
        $trJc = New-WEl "jc"
        Set-WAttr $trJc "val" "center"
        [void]$trPr.AppendChild($trJc)
        [void]$tr.AppendChild($trPr)
        for ($ci = 0; $ci -lt $widths.Count; $ci++) {
            $cellText = ""
            if ($ci -lt $rowData.Count) { $cellText = [string]$rowData[$ci] }
            $tc = New-WEl "tc"
            $tcPr = New-WEl "tcPr"
            $tcW = New-WEl "tcW"
            Set-WAttr $tcW "w" $widths[$ci]
            Set-WAttr $tcW "type" "dxa"
            [void]$tcPr.AppendChild($tcW)
            if ($isHeader) {
                $shd = New-WEl "shd"
                Set-WAttr $shd "val" "clear"
                Set-WAttr $shd "color" "auto"
                Set-WAttr $shd "fill" "E8EDF2"
                [void]$tcPr.AppendChild($shd)
            }
            $v = New-WEl "vAlign"
            Set-WAttr $v "val" "center"
            [void]$tcPr.AppendChild($v)
            [void]$tc.AppendChild($tcPr)
            $p = New-WEl "p"
            $pPr = New-WEl "pPr"
            $ps = New-WEl "pStyle"
            Set-WAttr $ps "val" "168"
            [void]$pPr.AppendChild($ps)
            $sp = New-WEl "spacing"
            Set-WAttr $sp "before" "0"
            Set-WAttr $sp "after" "0"
            [void]$pPr.AppendChild($sp)
            $jc = New-WEl "jc"
            if ($isHeader) { Set-WAttr $jc "val" "center" }
            elseif ($ci -eq 0 -or $widths[$ci] -lt 1500) { Set-WAttr $jc "val" "center" }
            else { Set-WAttr $jc "val" "left" }
            [void]$pPr.AppendChild($jc)
            [void]$p.AppendChild($pPr)
            [void]$p.AppendChild((New-WRun $cellText $fontSize $isHeader "宋体"))
            [void]$tc.AppendChild($p)
            [void]$tr.AppendChild($tc)
        }
        [void]$tbl.AppendChild($tr)
    }
    [void]$global:Body.AppendChild($tbl)
}

function Add-SimpleCaption([string]$text) {
    Add-Paragraph $text $false $false "宋体" 19 $true
}

function Register-Image([string]$sourcePath, [string]$caption, [string]$description) {
    if (-not (Test-Path -LiteralPath $sourcePath)) { throw "Image not found: $sourcePath" }
    $img = [System.Drawing.Image]::FromFile($sourcePath)
    $pxW = $img.Width; $pxH = $img.Height; $img.Dispose()
    $maxW = 5.95 * 914400; $maxH = 6.5 * 914400
    $cx = $maxW; $cy = $cx * $pxH / $pxW
    if ($cy -gt $maxH) { $cy = $maxH; $cx = $cy * $pxW / $pxH }
    $index = $global:ImageCounter
    $rId = "rId" + (100 + $index)
    $ext = [System.IO.Path]::GetExtension($sourcePath).ToLowerInvariant()
    if ($ext -ne ".png") { $ext = ".png" }
    $mediaName = "image_$($global:ReportMode)_$index$ext"
    [void]$global:Images.Add([ordered]@{
        Id = $rId
        Source = $sourcePath
        MediaName = $mediaName
        DocPrId = $index
    })
    $global:ImageCounter++
    $para = New-WEl "p"
    $pPr = New-WEl "pPr"
    $jc = New-WEl "jc"
    Set-WAttr $jc "val" "center"
    [void]$pPr.AppendChild($jc)
    [void]$para.AppendChild($pPr)
    $xml = @"
<w:r xmlns:w="$Wns" xmlns:r="$Rns">
  <w:drawing>
    <wp:inline xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" distT="0" distB="0" distL="0" distR="0">
      <wp:extent cx="$([int]$cx)" cy="$([int]$cy)"/>
      <wp:effectExtent l="0" t="0" r="0" b="0"/>
      <wp:docPr id="$index" name="Picture $index"/>
      <wp:cNvGraphicFramePr/>
      <a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
        <a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">
          <pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
            <pic:nvPicPr>
              <pic:cNvPr id="$index" name="$mediaName"/>
              <pic:cNvPicPr/>
            </pic:nvPicPr>
            <pic:blipFill>
              <a:blip r:embed="$rId"/>
              <a:stretch><a:fillRect/></a:stretch>
            </pic:blipFill>
            <pic:spPr>
              <a:xfrm><a:off x="0" y="0"/><a:ext cx="$([int]$cx)" cy="$([int]$cy)"/></a:xfrm>
              <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
            </pic:spPr>
          </pic:pic>
        </a:graphicData>
      </a:graphic>
    </wp:inline>
  </w:drawing>
</w:r>
"@
    $frag = $global:Doc.CreateDocumentFragment()
    $frag.InnerXml = $xml
    [void]$para.AppendChild($frag.FirstChild)
    $tbl = New-WEl "tbl"
    [void]$tbl.AppendChild($global:TemplateTblPr.CloneNode($true))
    $grid = New-WEl "tblGrid"
    $gc = New-WEl "gridCol"
    Set-WAttr $gc "w" "9071"
    [void]$grid.AppendChild($gc)
    [void]$tbl.AppendChild($grid)
    foreach ($kind in @("image", "desc")) {
        $tr = New-WEl "tr"
        $trPr = New-WEl "trPr"
        [void]$trPr.AppendChild((New-WEl "cantSplit"))
        $trJc = New-WEl "jc"
        Set-WAttr $trJc "val" "center"
        [void]$trPr.AppendChild($trJc)
        [void]$tr.AppendChild($trPr)
        $tc = New-WEl "tc"
        $tcPr = New-WEl "tcPr"
        $tcW = New-WEl "tcW"
        Set-WAttr $tcW "w" "9071"
        Set-WAttr $tcW "type" "dxa"
        [void]$tcPr.AppendChild($tcW)
        $v = New-WEl "vAlign"
        Set-WAttr $v "val" "center"
        [void]$tcPr.AppendChild($v)
        [void]$tc.AppendChild($tcPr)
        if ($kind -eq "image") {
            [void]$tc.AppendChild($para)
        } else {
            $dp = New-WEl "p"
            $dpp = New-WEl "pPr"
            $dps = New-WEl "pStyle"
            Set-WAttr $dps "val" "168"
            [void]$dpp.AppendChild($dps)
            $djc = New-WEl "jc"
            Set-WAttr $djc "val" "center"
            [void]$dpp.AppendChild($djc)
            [void]$dp.AppendChild($dpp)
            [void]$dp.AppendChild((New-WRun $description 17 $false "宋体"))
            [void]$tc.AppendChild($dp)
        }
        [void]$tr.AppendChild($tc)
        [void]$tbl.AppendChild($tr)
    }
    [void]$global:Body.AppendChild($tbl)
    Add-SimpleCaption $caption
}

function Add-CodeBlock([string[]]$lines) {
    $tbl = New-WEl "tbl"
    [void]$tbl.AppendChild($global:TemplateTblPr.CloneNode($true))
    $grid = New-WEl "tblGrid"
    $gc = New-WEl "gridCol"
    Set-WAttr $gc "w" "9071"
    [void]$grid.AppendChild($gc)
    [void]$tbl.AppendChild($grid)
    $tr = New-WEl "tr"
    $tc = New-WEl "tc"
    $tcPr = New-WEl "tcPr"
    $tcW = New-WEl "tcW"
    Set-WAttr $tcW "w" "9071"
    Set-WAttr $tcW "type" "dxa"
    [void]$tcPr.AppendChild($tcW)
    $shd = New-WEl "shd"
    Set-WAttr $shd "val" "clear"
    Set-WAttr $shd "color" "auto"
    Set-WAttr $shd "fill" "F4F6F8"
    [void]$tcPr.AppendChild($shd)
    [void]$tc.AppendChild($tcPr)
    foreach ($line in $lines) {
        $p = New-WEl "p"
        $pPr = New-WEl "pPr"
        $sp = New-WEl "spacing"
        Set-WAttr $sp "before" "0"
        Set-WAttr $sp "after" "0"
        Set-WAttr $sp "line" "240"
        Set-WAttr $sp "lineRule" "auto"
        [void]$pPr.AppendChild($sp)
        $jc = New-WEl "jc"
        Set-WAttr $jc "val" "left"
        [void]$pPr.AppendChild($jc)
        [void]$p.AppendChild($pPr)
        [void]$p.AppendChild((New-WRun $line 15 $false "Consolas"))
        [void]$tc.AppendChild($p)
    }
    [void]$tr.AppendChild($tc)
    [void]$tbl.AppendChild($tr)
    [void]$global:Body.AppendChild($tbl)
}

function Get-TableDdl([string]$tableName) {
    $sql = Get-Content -LiteralPath $SqlPath -Raw -Encoding UTF8
    $pattern = "(?ms)CREATE TABLE ``$tableName`` \(.*?\) ENGINE=InnoDB[^;]*;"
    $m = [regex]::Match($sql, $pattern)
    if (-not $m.Success) { throw "DDL not found for $tableName" }
    return ($m.Value -split "`r?`n")
}

function Add-PageBreak {
    $p = New-WEl "p"
    $r = New-WEl "r"
    $br = New-WEl "br"
    Set-WAttr $br "type" "page"
    [void]$r.AppendChild($br)
    [void]$p.AppendChild($r)
    [void]$global:Body.AppendChild($p)
}

function Save-Docx([System.Xml.XmlDocument]$doc, [string]$outputPath, [string]$authorLabel) {
    Copy-Item -LiteralPath $TemplateDocx -Destination $outputPath -Force
    $archive = [System.IO.Compression.ZipFile]::Open($outputPath, [System.IO.Compression.ZipArchiveMode]::Update)
    try {
        $old = $archive.GetEntry("word/document.xml")
        $old.Delete()
        $new = $archive.CreateEntry("word/document.xml", [System.IO.Compression.CompressionLevel]::Optimal)
        $s = $new.Open()
        $settings = New-Object System.Xml.XmlWriterSettings
        $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
        $settings.OmitXmlDeclaration = $false
        $w = [System.Xml.XmlWriter]::Create($s, $settings)
        $doc.Save($w)
        $w.Close(); $s.Close()

        $relEntry = $archive.GetEntry("word/_rels/document.xml.rels")
        $rr = New-Object System.IO.StreamReader($relEntry.Open(), [System.Text.Encoding]::UTF8)
        $relText = $rr.ReadToEnd(); $rr.Close()
        $relAdds = ""
        foreach ($img in $global:Images) {
            $relAdds += "<Relationship Id=`"$($img.Id)`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/image`" Target=`"media/$($img.MediaName)`"/>"
        }
        $relText = $relText.Replace("</Relationships>", $relAdds + "</Relationships>")
        $relEntry.Delete()
        $newRel = $archive.CreateEntry("word/_rels/document.xml.rels", [System.IO.Compression.CompressionLevel]::Optimal)
        $rw = New-Object System.IO.StreamWriter($newRel.Open(), (New-Object System.Text.UTF8Encoding($false)))
        $rw.Write($relText); $rw.Close()

        $ctEntry = $archive.GetEntry("[Content_Types].xml")
        $cr = New-Object System.IO.StreamReader($ctEntry.Open(), [System.Text.Encoding]::UTF8)
        $ctText = $cr.ReadToEnd(); $cr.Close()
        if ($ctText -notmatch 'Extension="png"') {
            $ctText = $ctText.Replace("</Types>", '<Default Extension="png" ContentType="image/png"/></Types>')
            $ctEntry.Delete()
            $newCt = $archive.CreateEntry("[Content_Types].xml", [System.IO.Compression.CompressionLevel]::Optimal)
            $cw = New-Object System.IO.StreamWriter($newCt.Open(), (New-Object System.Text.UTF8Encoding($false)))
            $cw.Write($ctText); $cw.Close()
        }
        foreach ($img in $global:Images) {
            $entryName = "word/media/$($img.MediaName)"
            $oldImg = $archive.GetEntry($entryName)
            if ($null -ne $oldImg) { $oldImg.Delete() }
            $newImg = $archive.CreateEntry($entryName, [System.IO.Compression.CompressionLevel]::Optimal)
            $is = $newImg.Open()
            $bytes = [System.IO.File]::ReadAllBytes($img.Source)
            $is.Write($bytes, 0, $bytes.Length)
            $is.Close()
        }

        $coreEntry = $archive.GetEntry("docProps/core.xml")
        if ($null -ne $coreEntry) {
            $coreReader = New-Object System.IO.StreamReader($coreEntry.Open(), [System.Text.Encoding]::UTF8)
            $coreText = $coreReader.ReadToEnd(); $coreReader.Close()
            $coreDoc = New-Object System.Xml.XmlDocument
            $coreDoc.PreserveWhitespace = $true
            $coreDoc.LoadXml($coreText)
            $nsm = New-Object System.Xml.XmlNamespaceManager($coreDoc.NameTable)
            $nsm.AddNamespace("cp", "http://schemas.openxmlformats.org/package/2006/metadata/core-properties")
            $nsm.AddNamespace("dc", "http://purl.org/dc/elements/1.1/")
            $nsm.AddNamespace("dcterms", "http://purl.org/dc/terms/")
            $now = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
            $title = $coreDoc.SelectSingleNode("//dc:title", $nsm)
            if ($title) { $title.InnerText = "校园活动与场馆预约平台课程设计报告（$authorLabel）" }
            $subj = $coreDoc.SelectSingleNode("//dc:subject", $nsm)
            if ($subj) { $subj.InnerText = "微服务架构系统开发综合实训" }
            $creator = $coreDoc.SelectSingleNode("//dc:creator", $nsm)
            if ($creator) { $creator.InnerText = $authorLabel }
            $desc = $coreDoc.SelectSingleNode("//dc:description", $nsm)
            if ($desc) { $desc.InnerText = "依据课程报告模板生成的校园活动与场馆预约平台个人报告（$authorLabel）" }
            $last = $coreDoc.SelectSingleNode("//cp:lastModifiedBy", $nsm)
            if ($last) { $last.InnerText = $authorLabel }
            $created = $coreDoc.SelectSingleNode("//dcterms:created", $nsm)
            if ($created) { $created.InnerText = $now }
            $modified = $coreDoc.SelectSingleNode("//dcterms:modified", $nsm)
            if ($modified) { $modified.InnerText = $now }
            $coreEntry.Delete()
            $newCore = $archive.CreateEntry("docProps/core.xml", [System.IO.Compression.CompressionLevel]::Optimal)
            $cs = $newCore.Open()
            $cwset = New-Object System.Xml.XmlWriterSettings
            $cwset.Encoding = New-Object System.Text.UTF8Encoding($false)
            $cwset.OmitXmlDeclaration = $false
            $cw = [System.Xml.XmlWriter]::Create($cs, $cwset)
            $coreDoc.Save($cw); $cw.Close(); $cs.Close()
        }
    } finally { $archive.Dispose() }
}

function Initialize-Report([string]$mode, [string]$authorLabel) {
    $doc = New-Object System.Xml.XmlDocument
    $doc.PreserveWhitespace = $true
    $doc.Load($global:TemplateXmlPath)
    $global:Doc = $doc
    $global:Ns = New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
    $global:Ns.AddNamespace("w", $Wns)
    $global:Body = $doc.SelectSingleNode("//w:body", $global:Ns)
    $orig = @($global:Body.ChildNodes)
    $global:TemplateTblPr = $orig[24].SelectSingleNode("./w:tblPr", $global:Ns).CloneNode($true)
    $sectPr = $orig[$orig.Count - 1].CloneNode($true)
    $keep = @()
    for ($i = 0; $i -le 17; $i++) { $keep += $orig[$i].CloneNode($true) }
    while ($global:Body.HasChildNodes) { [void]$global:Body.RemoveChild($global:Body.FirstChild) }
    foreach ($n in $keep) { [void]$global:Body.AppendChild($n) }
    $global:Images = New-Object System.Collections.ArrayList
    $global:ImageCounter = 0
    $global:ReportMode = $mode
    $global:SectionPr = $sectPr

    foreach ($p in $global:Body.SelectNodes("./w:p", $global:Ns)) {
        $texts = $p.SelectNodes(".//w:t", $global:Ns)
        $full = (($texts | ForEach-Object { $_.InnerText }) -join "").Trim()
        $new = $null
        if ($full -like "项目名称：*") { $new = "项目名称：校园活动与场馆预约平台" }
        elseif ($full -like "学生姓名：*") { $new = "学生姓名：$authorLabel（姓名待确认）" }
        elseif ($full -like "学　　号：*") { $new = "学　　号：待确认" }
        elseif ($full -like "专业班级：*") { $new = "专业班级：待确认" }
        elseif ($full -like "指导教师：*") { $new = "指导教师：待确认" }
        elseif ($full -like "完成日期：*") { $new = "完成日期：2026年12月16日" }
        elseif ($full -like "本报告适用于*") { $new = "本报告适用于2024级计算机科学与技术（非师范）专业《微服务架构系统开发综合实训》。以实际开发的校园活动与场馆预约平台微服务项目为对象，由制作者 A、B 分工完成，每位学生独立完成所负责功能模块的设计与实现，并独立撰写个人报告。" }
        if ($null -ne $new -and $texts.Count -gt 0) {
            $texts[0].InnerText = $new
            for ($i = 1; $i -lt $texts.Count; $i++) { $texts[$i].InnerText = "" }
        }
    }
}

function Add-CommonChapter1([string]$author) {
    Add-Heading "1 项目概述、需求分析与技术选型" 1 $false $true
    Add-Heading "1.1 项目背景、目标及范围" 2
    Add-Paragraph "本项目面向高校校园活动与场馆预约场景，围绕用户、场馆、预约、评价统计的业务闭环建设微服务系统。传统人工登记存在场馆信息分散、审核过程不透明、同一场馆重复预约、取消后资源释放不及时、评价数据难汇总等问题。系统划分为 user-service、venue-service、reservation-service、feedback-service 和 gateway-service 五个 Maven 子模块。"
    Add-Paragraph "项目目标包括：用户注册、BCrypt 登录校验、角色与信用分管理；场馆分类、发布、审核、修改、下架和条件锁定；预约创建、审核、签到、完成、取消、过期扫描及 Feign 补偿；仅允许预约人评价已完成预约；通过 Feign 聚合 ECharts 统计数据；通过 Nacos、Gateway 与 OpenFeign 实现服务治理和统一入口。"
    if ($author -eq "A") {
        Add-Paragraph "A 负责 user-service 与 venue-service 的设计、实现、数据库和模块测试，并主责公共联调与 Gateway 公共基础设施验证；协作复核 reservation-service、feedback-service 的跨服务调用和公共测试结果。本报告重点展开 A 负责的用户与场馆模块。"
    } else {
        Add-Paragraph "B 负责 reservation-service 与 feedback-service 的设计、实现、数据库和模块测试，并协助公共联调与 A 模块结果复核；协作参与 Gateway 混合分组联调。本报告重点展开 B 负责的预约与评价统计模块。"
    }
    Add-Paragraph "项目边界为后端微服务、MySQL 数据库、Swagger/HTTP 接口、JUnit 单元测试、PowerShell 联调脚本、JMeter 与禅道记录；项目未开发 Vue/Element Plus 前端页面，未引入 Quartz，实际定时任务采用 Spring @Scheduled。"

    Add-Heading "1.2 用户角色与功能需求" 2
    Add-Table @("编号", "模块", "角色及功能", "主要业务规则") @(
        @("F01", "用户管理（A主责，B协作）", "STUDENT/TEACHER/ORGANIZER/ADMIN：注册、登录、资料维护、管理员启禁用、信用分查询与扣减", "用户名、学号唯一；BCrypt 存密码；禁用用户不能发布或预约；信用分低于60不可预约；仅管理员可修改启用状态"),
        @("F02", "场馆管理（A主责，B协作）", "分类查询/新增；场馆发布、修改、删除、下架、管理员审核、分页查询、lock/unlock/finish", "发布者须启用；capacity≥1、fee≥0、startTime<endTime；初始 PENDING_AUDIT；仅 AVAILABLE 可锁定；条件 UPDATE 记录锁单单号"),
        @("F03", "预约管理（B主责，A协作）", "预约创建、查询、管理员审核、签到、完成、取消、Spring @Scheduled 过期扫描", "不能预约自己发布场馆；状态机流转；锁失败409；保存失败/unlock或finish失败执行补偿或回滚；终态不可逆"),
        @("F04", "评价统计（B主责，A协作）", "提交评价、分页查询、场馆平均分、overview/trend/usage/score-distribution 与每日快照", "仅 COMPLETED 且预约人匹配可评价；score 1~5；uk_reservation_user 防重复；Feign 分页 PAGE_SIZE=100；快照幂等 upsert")
    ) @(800, 1984, 2800, 3487) 15

    Add-Heading "1.3 非功能需求" 2
    Add-Paragraphs @(
        "（1）安全性：密码使用 BCrypt 单向哈希保存，UserVO 不包含 password；启禁用、审核、签到、完成和取消通过 user-service 校验真实角色；凭据通过 MYSQL_USERNAME、MYSQL_PASSWORD 环境变量注入，不写入源码。",
        "（2）可靠性与一致性：项目不建立跨库外键，跨服务仅保存业务 ID；场馆锁定、解锁和结束使用带状态与预约单号条件的单条 UPDATE；预约保存或远端状态联动失败时执行补偿或回滚；预约过期由 @Scheduled 定时扫描。",
        "（3）性能与并发：分页页大小上限100，HikariCP 最大连接数10；Feign 连接超时3000ms、读取超时5000ms；统计聚合按100条分页；50并发 lock 实测仅1个成功；JMeter 100请求错误率0%。",
        "（4）易用性与可维护性：各业务服务按 entity、dto、vo、mapper、service、controller、feign、config、aop 分层；Controller 使用 @Valid、@Tag、@Operation；统一 Result<T>、BusinessException 与 GlobalExceptionHandler。",
        "（5）数据隔离：MySQL 中建立 campus_user、campus_venue、campus_reservation、campus_feedback 四个逻辑库，各服务只访问自己的数据库；Nacos 分组为 A/网关 zqw151、B yjx144，并通过多分组客户端完成跨组发现。"
    )

    Add-Heading "1.4 技术选型与版本" 2
    Add-Table @("技术类别", "组件与实际版本", "选用依据及项目用途") @(
        @("后端与持久层", "JDK 17.0.12；Spring Boot 3.2.4；MyBatis-Plus 3.5.5；MySQL 8.0.34；Connector/J 8.0.33；Lombok", "Spring Boot 3.2 基于 Spring 6/Jakarta，需 JDK 17；MyBatis-Plus 提供分页、条件和通用 CRUD；MySQL 承载4个逻辑库"),
        @("服务治理", "Spring Cloud 2023.0.1；Spring Cloud Alibaba 2023.0.1.0；Nacos 2.3.2；Gateway 4.1.2；OpenFeign 4.1.1；LoadBalancer 4.1.2", "版本组合对齐 Spring Boot 3.2.4；Nacos 注册发现；Gateway lb:// 路由；Feign 远程调用；多分组 DiscoveryClient 适配 zqw151/yjx144"),
        @("前端与可视化", "未使用 Vue/Element Plus；Springdoc OpenAPI 2.3.0（Swagger UI）；ECharts 可消费 JSON", "项目聚焦后端微服务，未开发前端页面；通过 Swagger UI、Gateway HTTP 响应与 categories/values JSON 验证表现层"),
        @("构建与任务", "Maven 3.9.5（父工程要求3.8+，Wrapper配置3.9.9）；Spring Boot Maven Plugin；Spring @Scheduled（未引入 Quartz）", "父工程统一版本管理，5个子模块生成可执行 JAR；ReservationExpireTask 按 fixedDelay=60000ms、initialDelay=30000ms 扫描过期预约"),
        @("协作与测试", "GitHub；JUnit 5；Mockito；PowerShell HttpClient；Swagger/Postman；JMeter 5.6.3；禅道22.7", "18项 JUnit、68项端到端联调、100请求压测、24条禅道用例和缺陷回归；不得伪造未执行的记录")
    ) @(1700, 3900, 3471) 15
}

function Add-CommonChapter2([string]$author) {
    $archImg = Join-Path $ProjectRoot "docs\test-evidence\architecture-yjx144-20261216.png"
    $erImg = Join-Path $AuditDir "assets\er.png"
    Add-Heading "2 微服务总体架构设计" 1 $false $true
    Add-Heading "2.1 系统总体架构" 2
    Add-Paragraph "系统采用客户端/API调用、Gateway 统一入口、Nacos 注册发现、四个业务微服务、各自独立 MySQL 逻辑库的结构。Gateway 使用 6 条 lb:// 路由；Nacos 中 A/网关服务注册在 zqw151，B 服务注册在 yjx144；B 模块与 Gateway 使用多分组发现客户端完成跨组调用。"
    Register-Image $archImg "图2-1 微服务总体架构图" "图类型：总体架构图；对应项目：校园活动与场馆预约平台；图说明：客户端经 Gateway 访问，Nacos 分组为 zqw151/yjx144，四个业务服务分别访问独立 MySQL 逻辑库，跨服务通过 Feign 或 Gateway 路由协作。"

    Add-Heading "2.2 服务拆分与职责边界" 2
    Add-Paragraph "项目依据业务能力、数据所有权和独立启动要求拆分服务。各服务使用自己的逻辑库，跨服务只保存逻辑业务 ID；gateway-service 不持有数据库，只负责路由、CORS 与日志过滤。"
    Add-Table @("服务名称", "主要职责及对应需求", "数据归属", "依赖/调用服务") @(
        @("user-service（A主责，B协作）", "注册、登录、资料、状态、角色、信用分（F01）", "campus_user.sys_user（A）", "无出站 Feign；被 venue-service、reservation-service 调用"),
        @("venue-service（A主责，B协作）", "分类、发布、审核、修改、下架、条件锁/解锁/结束（F02）", "campus_venue.venue_category、venue（A）", "Feign→user-service；被 reservation-service、feedback-service 调用"),
        @("reservation-service（B主责，A协作）", "预约创建、审核、签到、完成、取消、过期扫描（F03）", "campus_reservation.reservation（B）", "Feign→user-service、venue-service；被 feedback-service 调用"),
        @("feedback-service（B主责，A协作）", "评价、平均分、ECharts 聚合、每日快照（F04）", "campus_feedback.feedback、stat_snapshot（B）", "Feign→reservation-service、venue-service"),
        @("gateway-service（公共：A主责，B协作）", "统一路由、CORS、GlobalFilter、多分组响应式发现", "无数据库", "lb://user-service、venue-service、reservation-service、feedback-service")
    ) @(2000, 2900, 1900, 2271) 15
    if ($author -eq "A") {
        Add-Paragraph "A 负责的 user-service 与 venue-service 位于业务链路的上游，分别维护账号/信用和场馆生命周期/并发锁；A 同时维护 Gateway 多分组响应式发现并主执行公共测试。"
    } else {
        Add-Paragraph "B 负责的 reservation-service 与 feedback-service 位于履约与反馈统计环节，通过 Feign 调用 A 的用户/场馆接口，并使用 yjx144 注册分组及 yjx144,zqw151 多分组发现保持调用链可用。"
    }

    Add-Heading "2.3 服务治理设计与验证" 2 $true
    Add-Table @("技术项", "实现方式或配置要点", "验证材料/位置") @(
        @("Nacos 服务注册与发现", "Nacos Discovery；server-addr=127.0.0.1:8848；user/venue/gateway 默认组 zqw151；reservation/feedback 默认组 yjx144；B通过 MultiGroupNacosDiscoveryConfiguration 查询 yjx144,zqw151；Gateway通过 MultiGroupReactiveDiscoveryConfiguration 查询 zqw151,yjx144", "五个 application.yml；b-runtime/a-runtime 日志；docs/test-evidence/public-integration-yjx144-20261216/nacos-group-verification.json 与 nacos-services-yjx144-20261216.png"),
        @("服务间远程调用", "@EnableFeignClients；UserClient、VenueClient、ReservationClient；连接超时3000ms、读取超时5000ms；远端失败返回业务异常，预约创建/取消/完成执行补偿或回滚", "各服务 feign 包；ReservationServiceImpl.create/audit/cancel/complete/expireScan；UT-B07补偿测试；68项联调"),
        @("网关路由", "Spring Cloud Gateway 4.1.2；6条 lb:// 路由；globalcors；RequestLogGlobalFilter；management.endpoint.gateway.enabled=true；多分组发现", "gateway-service/application.yml；RequestLogGlobalFilter.java；MultiGroupReactiveDiscoveryConfiguration.java；Gateway真实响应截图与68项联调"),
        @("负载均衡", "spring-cloud-starter-loadbalancer；路由 URI 均使用 lb://服务名；依据多分组 DiscoveryClient 返回的健康实例转发", "各服务 pom.xml；Gateway route uri；2026-12-16 68/68联调与 Nacos 分组实测")
    ) @(1800, 4400, 2871) 15
    Add-Paragraph "服务治理以「服务注册发现、统一入口、显式超时、条件更新与补偿」为核心。公共治理部分由 A 主责验证与归档，B 协助复核预约、评价与统计链路；原项目历史上曾使用单一 zqw151 分组，当前实际配置已按本次任务拆分为 zqw151（A/网关）与 yjx144（B），历史截图仅作为历史证据保留并标注日期。"
}

$TableFields = @{
    "sys_user" = @(
        @("id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "用户ID"),
        @("username", "VARCHAR(50)", "NOT NULL, UNIQUE uk_username", "—", "用户名"),
        @("password", "VARCHAR(255)", "NOT NULL", "—", "BCrypt密码哈希"),
        @("real_name", "VARCHAR(50)", "NULL", "NULL", "真实姓名"),
        @("student_no", "VARCHAR(30)", "NULL, UNIQUE uk_student_no", "NULL", "学号/工号"),
        @("college", "VARCHAR(100)", "NULL", "NULL", "学院"),
        @("phone", "VARCHAR(20)", "NULL", "NULL", "手机号"),
        @("role", "VARCHAR(20)", "NOT NULL, IDX idx_role", "'STUDENT'", "STUDENT/TEACHER/ORGANIZER/ADMIN"),
        @("credit_score", "INT", "NOT NULL", "100", "信用分，最低0"),
        @("status", "TINYINT", "NOT NULL, IDX idx_status", "1", "1启用 0禁用"),
        @("create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间"),
        @("update_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP", "更新时间")
    )
    "venue_category" = @(
        @("id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "分类ID"),
        @("name", "VARCHAR(50)", "NOT NULL, UNIQUE uk_category_name", "—", "分类名称"),
        @("description", "VARCHAR(200)", "NULL", "NULL", "分类描述"),
        @("status", "TINYINT", "NOT NULL", "1", "1启用 0停用")
    )
    "venue" = @(
        @("id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "场馆ID"),
        @("publisher_id", "BIGINT", "NOT NULL, IDX idx_publisher", "—", "发布者用户ID（逻辑关联 sys_user.id）"),
        @("category_id", "BIGINT", "NOT NULL, IDX idx_category", "—", "分类ID（逻辑关联 venue_category.id）"),
        @("name", "VARCHAR(200)", "NOT NULL", "—", "场馆/活动名称"),
        @("venue_type", "VARCHAR(50)", "NULL", "NULL", "报告厅/体育馆/活动室等"),
        @("location", "VARCHAR(200)", "NULL", "NULL", "位置"),
        @("description", "TEXT", "NULL", "NULL", "描述"),
        @("capacity", "INT", "NOT NULL", "1", "容量"),
        @("fee", "DECIMAL(10,2)", "NOT NULL", "0.00", "费用"),
        @("start_time", "DATETIME", "NULL, IDX idx_start_time", "NULL", "开放开始时间"),
        @("end_time", "DATETIME", "NULL", "NULL", "开放结束时间"),
        @("status", "VARCHAR(30)", "NOT NULL, IDX idx_status", "'PENDING_AUDIT'", "PENDING_AUDIT/AVAILABLE/LOCKED/FINISHED/OFFLINE"),
        @("locked_reservation_no", "VARCHAR(64)", "NULL", "NULL", "当前锁定预约单号"),
        @("create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间"),
        @("update_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP", "更新时间")
    )
    "reservation" = @(
        @("id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "预约ID"),
        @("reservation_no", "VARCHAR(64)", "NOT NULL, UNIQUE uk_reservation_no, IDX idx_reservation_no", "—", "预约单号"),
        @("user_id", "BIGINT", "NOT NULL, IDX idx_user", "—", "预约人用户ID（逻辑关联用户库）"),
        @("venue_id", "BIGINT", "NOT NULL, IDX idx_venue", "—", "场馆ID（逻辑关联场馆库）"),
        @("venue_name", "VARCHAR(200)", "NULL", "NULL", "场馆名称快照"),
        @("fee_snapshot", "DECIMAL(10,2)", "NULL", "NULL", "费用快照（来源于场馆服务）"),
        @("start_time", "DATETIME", "NULL, IDX idx_start_time", "NULL", "预约开始时间"),
        @("end_time", "DATETIME", "NULL", "NULL", "预约结束时间"),
        @("participants", "INT", "NOT NULL", "1", "参与人数"),
        @("status", "VARCHAR(30)", "NOT NULL, IDX idx_status", "'PENDING_AUDIT'", "PENDING_AUDIT/APPROVED/CANCELLED/CHECKED_IN/COMPLETED"),
        @("create_time", "DATETIME", "NULL, IDX idx_create_time", "CURRENT_TIMESTAMP", "创建时间"),
        @("update_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP", "更新时间")
    )
    "feedback" = @(
        @("id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "评价ID"),
        @("reservation_id", "BIGINT", "NOT NULL, UK uk_reservation_user, IDX idx_reservation", "—", "预约ID（逻辑关联预约库）"),
        @("user_id", "BIGINT", "NOT NULL, UK uk_reservation_user, IDX idx_user", "—", "评价用户ID（逻辑关联用户库）"),
        @("venue_id", "BIGINT", "NOT NULL, IDX idx_venue", "—", "场馆ID（逻辑关联场馆库）"),
        @("score", "TINYINT", "NOT NULL, CHECK chk_feedback_score (1~5)", "—", "评分 1~5"),
        @("content", "VARCHAR(500)", "NULL", "NULL", "评价内容"),
        @("create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间"),
        @("update_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP", "更新时间")
    )
    "stat_snapshot" = @(
        @("id", "BIGINT", "PK, AUTO_INCREMENT, NOT NULL", "—", "快照ID"),
        @("stat_date", "DATE", "NOT NULL, UK uk_date_venue", "—", "统计日期"),
        @("venue_id", "BIGINT", "NULL, UK uk_date_venue", "NULL", "场馆ID（逻辑关联场馆库）"),
        @("reservation_count", "INT", "NOT NULL", "0", "预约数"),
        @("checkin_count", "INT", "NOT NULL", "0", "签到数"),
        @("avg_score", "DECIMAL(5,2)", "NULL", "NULL", "平均评分"),
        @("create_time", "DATETIME", "NULL", "CURRENT_TIMESTAMP", "创建时间")
    )
}

function Add-DatabaseTable([string]$db, [string]$table, [string]$owner, [string]$purpose) {
    Add-Paragraph "所属服务：$owner    数据表：$db.$table    用途：$purpose" $true $false "宋体" 19
    Add-Table @("字段名称", "类型/长度", "约束/索引", "默认值", "字段说明") $TableFields[$table] @(1500, 1400, 2400, 1400, 2371) 15
}

function Add-CommonChapter3([string]$author) {
    $erImg = Join-Path $AuditDir "assets\er.png"
    Add-Heading "3 数据库设计" 1 $false $true
    Add-Heading "3.1 数据模型与服务数据归属" 2
    Add-Paragraph "项目在 MySQL 8.0 中建立4个独立逻辑库、6张核心业务表。sys_user 与 venue 相关表由 A 主责，reservation、feedback、stat_snapshot 由 B 主责；服务之间只保存逻辑业务 ID，不建立跨库外键，跨服务数据通过 Feign 获取。"
    Register-Image $erImg "图3-1 数据库 E-R 图" "图类型：数据库 E-R 与跨服务逻辑关联图；对应模块：全项目；图说明：4个逻辑库、6张核心表，sys_user/publisher_id/user_id/venue_id/reservation_id 均为逻辑业务 ID，无数据库外键，跨服务一致性由校验、条件更新、补偿和定时任务保证。"
    Add-Paragraph "下图/下表按实际 SQL 脚本与实体类编制。A 报告重点解析用户与场馆表，并完整保留 B 主责表的字段、约束和数据归属；B 报告重点解析预约、评价与快照表，并完整保留 A 主责表。"

    Add-Heading "3.2 数据表结构与约束" 2 $true
    $sql = Get-Content -LiteralPath $SqlPath -Raw -Encoding UTF8
    if ($author -eq "A") {
        Add-Paragraph "以下三张表由 A 主责。数据库约束与索引均来自 sql/campus_venue_init.sql；信用分、启用状态和场馆并发锁字段直接支撑 F01、F02。"
        Add-DatabaseTable "campus_user" "sys_user" "user-service（A主责，B协作）" "平台用户表"
        Add-DatabaseTable "campus_venue" "venue_category" "venue-service（A主责，B协作）" "场馆分类表"
        Add-DatabaseTable "campus_venue" "venue" "venue-service（A主责，B协作）" "场馆表"
        Add-Paragraph "表结构说明：sys_user 的 uk_username、uk_student_no 防止重复注册，role/status 索引支撑角色和启禁用查询；venue_category 通过 uk_category_name 防重复；venue 的 idx_publisher、idx_category、idx_status、idx_start_time 支撑归属、分类、状态与时间检索，locked_reservation_no 仅在 LOCKED 状态保存当前预约单号。"
        Add-Paragraph "A 主责表 DDL 片段（来源 sql/campus_venue_init.sql）：" $true $false
        Add-CodeBlock (Get-TableDdl "sys_user")
        Add-CodeBlock (Get-TableDdl "venue")
        Add-Paragraph "以下三张表由 B 主责，A 协作；A 报告完整保留其数据字典，以说明跨服务逻辑关联字段及预约/评价对场馆状态的影响。"
        Add-DatabaseTable "campus_reservation" "reservation" "reservation-service（B主责，A协作）" "场馆预约表"
        Add-DatabaseTable "campus_feedback" "feedback" "feedback-service（B主责，A协作）" "场馆评价表"
        Add-DatabaseTable "campus_feedback" "stat_snapshot" "feedback-service（B主责，A协作）" "每日统计快照表"
        Add-Paragraph "协作说明：reservation 的 venue_id/fee_snapshot 由 reservation-service 保存，A 的 venue 接口只返回当前场馆数据；feedback 的 uk_reservation_user 防止同一预约重复评价，stat_snapshot 的 uk_date_venue 支撑幂等写入。A 不直接读写这些表。"
    } else {
        Add-Paragraph "以下三张表由 B 主责。数据库约束与索引均来自 sql/campus_venue_init.sql；预约状态机、评价唯一约束和快照幂等键直接支撑 F03、F04。"
        Add-DatabaseTable "campus_reservation" "reservation" "reservation-service（B主责，A协作）" "场馆预约表"
        Add-DatabaseTable "campus_feedback" "feedback" "feedback-service（B主责，A协作）" "场馆评价表"
        Add-DatabaseTable "campus_feedback" "stat_snapshot" "feedback-service（B主责，A协作）" "每日统计快照表"
        Add-Paragraph "表结构说明：reservation_no 唯一并建立索引，user_id/venue_id/status 支撑列表筛选与状态流转，venue_name 与 fee_snapshot 保持历史快照；feedback 的 uk_reservation_user(reservation_id,user_id) 从数据库层防重复评价，score 由 CHECK 限制1~5；stat_snapshot 的 uk_date_venue(stat_date,venue_id) 支撑 ON DUPLICATE KEY UPDATE。"
        Add-Paragraph "B 主责表 DDL 片段（来源 sql/campus_venue_init.sql）：" $true $false
        Add-CodeBlock (Get-TableDdl "reservation")
        Add-CodeBlock (Get-TableDdl "feedback")
        Add-CodeBlock (Get-TableDdl "stat_snapshot")
        Add-Paragraph "以下三张表由 A 主责，B 协作；B 报告完整保留其数据字典，以说明预约与评价依赖的用户、场馆和分类数据边界。"
        Add-DatabaseTable "campus_user" "sys_user" "user-service（A主责，B协作）" "平台用户表"
        Add-DatabaseTable "campus_venue" "venue_category" "venue-service（A主责，B协作）" "场馆分类表"
        Add-DatabaseTable "campus_venue" "venue" "venue-service（A主责，B协作）" "场馆表"
        Add-Paragraph "协作说明：reservation-service 通过 Feign 查询 user-service 的状态/信用分和 venue-service 的场馆/锁；feedback-service 通过 Feign 查询 reservation-service 与 venue-service。B 不跨库查询 A 的表，也不在 campus_reservation/campus_feedback 中建立外键。"
    }

    Add-Heading "3.3 数据访问层设计" 2
    $mapperRows = if ($author -eq "A") {
        @(
            @("SysUser / sys_user", "SysUserMapper extends BaseMapper<SysUser>（user-service）", "A主责：通用 CRUD、唯一性统计、分页；deductCredit 使用 @Update 条件扣分 GREATEST(credit_score-points,0)；代码：user-service/.../mapper/SysUserMapper.java"),
            @("VenueCategory / venue_category", "VenueCategoryMapper extends BaseMapper<VenueCategory>（venue-service）", "A主责：分类 CRUD、名称唯一统计、全部/启用分类查询；代码：venue-service/.../mapper/VenueCategoryMapper.java"),
            @("Venue / venue", "VenueMapper extends BaseMapper<Venue>（venue-service）", "A主责：分页与 CRUD；lockVenue/unlockVenue/finishVenue 使用单条条件 UPDATE；代码：venue-service/.../mapper/VenueMapper.java"),
            @("Reservation / reservation", "ReservationMapper extends BaseMapper<Reservation>（reservation-service）", "B主责、A协作：通用 CRUD、LambdaQueryWrapper 条件分页；过期扫描由 ReservationServiceImpl 查询"),
            @("Feedback / feedback", "FeedbackMapper extends BaseMapper<Feedback>（feedback-service）", "B主责、A协作：分页、唯一性校验；@Select 平均分、评价数和1~5分分布"),
            @("StatSnapshot / stat_snapshot", "StatSnapshotMapper extends BaseMapper<StatSnapshot>（feedback-service）", "B主责、A协作：upsert 使用 ON DUPLICATE KEY UPDATE 写日快照")
        )
    } else {
        @(
            @("Reservation / reservation", "ReservationMapper extends BaseMapper<Reservation>（reservation-service）", "B主责：通用 CRUD；Service 用 LambdaQueryWrapper 组装单号、用户、场馆、状态筛选和分页；过期扫描由 ReservationServiceImpl 组合查询 LIMIT 200"),
            @("Feedback / feedback", "FeedbackMapper extends BaseMapper<Feedback>（feedback-service）", "B主责：分页与唯一性校验；@Select 计算平均分、按 venue_id 平均分/评价数、1~5分分布；不按日期聚合"),
            @("StatSnapshot / stat_snapshot", "StatSnapshotMapper extends BaseMapper<StatSnapshot>（feedback-service）", "B主责：upsert 使用 ON DUPLICATE KEY UPDATE，依赖 uk_date_venue 实现幂等；代码：feedback-service/.../mapper/StatSnapshotMapper.java"),
            @("SysUser / sys_user", "SysUserMapper extends BaseMapper<SysUser>（user-service）", "A主责、B协作：唯一性统计、分页、deductCredit 原子扣分"),
            @("VenueCategory / venue_category", "VenueCategoryMapper extends BaseMapper<VenueCategory>（venue-service）", "A主责、B协作：分类 CRUD 与名称唯一性统计"),
            @("Venue / venue", "VenueMapper extends BaseMapper<Venue>（venue-service）", "A主责、B协作：分页 CRUD；lock/unlock/finish 带状态与单号条件 UPDATE")
        )
    }
    Add-Table @("实体/数据表", "Mapper或访问接口", "主要操作及实现说明") $mapperRows @(2200, 3200, 3671) 15
    Add-Paragraph "事务边界：每个服务在自己的数据源内完成单条 CRUD 或条件 UPDATE；不建立跨库事务。场馆 lock/unlock/finish 的条件 UPDATE 是并发控制最小原子单元；预约保存失败使用同一预约单号调用 unlock 补偿；评价写入由唯一约束兜底；统计快照由 upsert 幂等写入。"
}

function Get-ApiRows([string]$author) {
    $userRows = @(
        @("API-U01 / user-service（A主责）", "POST /api/users/register", "username、password、realName、studentNo、college、phone、role；公开", "校验用户名/学号唯一；BCrypt 保存密码；creditScore=100、status=1；返回脱敏 UserVO"),
        @("API-U02 / user-service（A主责）", "POST /api/users/login", "username、password；公开", "校验存在、密码匹配、status=1；错误返回401/403业务码"),
        @("API-U03 / user-service（A主责）", "GET /api/users/{id}", "id；查询接口", "返回脱敏 UserVO，不返回 password"),
        @("API-U04 / user-service（A主责）", "PUT /api/users/{id}", "id、UserUpdateDTO；当前接口未做 JWT 鉴权", "更新资料并返回 UserVO"),
        @("API-U05 / user-service（A主责）", "PUT /api/users/{id}/status", "id、status(0/1)、X-User-Id/operatorId；管理员校验", "仅 ADMIN 可修改；status=0 禁用，status=1 启用；返回 UserVO"),
        @("API-U06 / user-service（A主责）", "GET /api/users/{id}/status", "id；Feign 内部调用", "返回 InternalUserStatusVO：id、status、role、creditScore"),
        @("API-U07 / user-service（A主责）", "PUT /api/users/{id}/credit/deduct", "id、points(1~100)；内部接口", "GREATEST(credit_score-points,0) 原子扣减并返回 UserVO"),
        @("API-U08 / user-service（A主责）", "GET /api/users", "page、size(≤100)、username、role、status；查询接口", "分页返回脱敏用户列表")
    )
    $venueRows = @(
        @("API-V01 / venue-service（A主责）", "POST /api/venues", "VenueCreateDTO；发布者", "Feign 校验用户启用；capacity≥1、fee≥0、startTime<endTime；初始 PENDING_AUDIT"),
        @("API-C01 / venue-service（A主责）", "GET /api/categories", "无；公开接口（当前未配置管理员鉴权）", "返回全部场馆分类及 status"),
        @("API-C02 / venue-service（A主责）", "POST /api/categories", "name、description；公开接口（当前未配置管理员鉴权）", "分类名称唯一；新增并返回 VenueCategoryVO"),
        @("API-V02 / venue-service（A主责）", "GET /api/venues", "page、size(≤100)、name、categoryId、status、minFee、maxFee；查询接口", "分页返回场馆及分类名称，实际不接收 publisherId 筛选参数"),
        @("API-V03 / venue-service（A主责）", "GET /api/venues/{id}", "id；查询/Feign 内部调用", "返回场馆详情；不存在返回404"),
        @("API-V04 / venue-service（A主责）", "PUT /api/venues/{id}", "VenueUpdateDTO、X-User-Id/operatorId；发布者或管理员", "校验归属和状态；非管理员修改待审核/已下架场馆后进入 PENDING_AUDIT；LOCKED/FINISHED 拒绝"),
        @("API-V05 / venue-service（A主责）", "DELETE /api/venues/{id}", "id、X-User-Id/operatorId；发布者或管理员", "LOCKED拒绝；AVAILABLE/FINISHED转OFFLINE；PENDING_AUDIT/OFFLINE删除记录"),
        @("API-V06 / venue-service（A主责）", "PUT /api/venues/{id}/audit", "id、pass=true|false、X-User-Id/operatorId；管理员", "PENDING_AUDIT→AVAILABLE（pass=true）或 OFFLINE（pass=false）"),
        @("API-V07 / venue-service（A主责）", "PUT /api/venues/{id}/offline", "id、X-User-Id/operatorId；发布者或管理员", "仅 AVAILABLE→OFFLINE"),
        @("API-V08 / venue-service（A主责）", "PUT /api/venues/{id}/lock", "id、reservationNo；reservation-service Feign 内部调用", "单条 UPDATE WHERE status='AVAILABLE'；成功写 locked_reservation_no 并转 LOCKED，返回 boolean"),
        @("API-V09 / venue-service（A主责）", "PUT /api/venues/{id}/unlock", "id、reservationNo；内部补偿调用", "WHERE status='LOCKED' AND 单号匹配→AVAILABLE并清空单号"),
        @("API-V10 / venue-service（A主责）", "PUT /api/venues/{id}/finish", "id、reservationNo；reservation-service 内部调用", "WHERE status='LOCKED' AND 单号匹配→FINISHED")
    )
    $reservationRows = @(
        @("API-R01 / reservation-service（B主责）", "POST /api/reservations", "userId、venueId、startTime、endTime、participants；预约人", "Feign 校验用户/场馆、非自预约、信用≥60；lock 成功后保存 PENDING_AUDIT；失败补偿 unlock"),
        @("API-R02 / reservation-service（B主责）", "GET /api/reservations", "page、size(≤100)、reservationNo、userId、venueId、status；查询接口", "分页返回预约记录"),
        @("API-R03 / reservation-service（B主责）", "GET /api/reservations/{id}", "id；查询/Feign 内部调用", "返回预约详情和费用快照"),
        @("API-R04 / reservation-service（B主责）", "PUT /api/reservations/{id}/audit", "id、pass、X-User-Id/operatorId；管理员", "PENDING_AUDIT→APPROVED 或 CANCELLED；拒绝时调用 venue unlock"),
        @("API-R05 / reservation-service（B主责）", "PUT /api/reservations/{id}/checkin", "id、X-User-Id/operatorId；预约人", "APPROVED→CHECKED_IN"),
        @("API-R06 / reservation-service（B主责）", "PUT /api/reservations/{id}/complete", "id、X-User-Id/operatorId；预约人或管理员", "CHECKED_IN/APPROVED→COMPLETED 并调用 venue finish；失败回滚"),
        @("API-R07 / reservation-service（B主责）", "PUT /api/reservations/{id}/cancel", "id、X-User-Id/operatorId；预约人或管理员", "PENDING_AUDIT/APPROVED→CANCELLED 并 unlock；失败回滚"),
        @("API-R08 / reservation-service（B主责）", "POST /api/reservations/expire-scan", "无；手动触发/测试", "扫描 PENDING_AUDIT/APPROVED 超时记录，单批最多200条，自动取消并解锁")
    )
    $feedbackRows = @(
        @("API-F01 / feedback-service（B主责）", "POST /api/feedback", "reservationId、userId、score(1~5)、content；服务层校验预约人", "仅 COMPLETED 且 userId 匹配；强制唯一约束；venueId 取预约详情；返回 FeedbackVO"),
        @("API-F02 / feedback-service（B主责）", "GET /api/feedback", "page、size(≤100)、venueId、userId、reservationId；查询接口", "分页返回 FeedbackVO"),
        @("API-F03 / feedback-service（B主责）", "GET /api/feedback/venue/{venueId}/average", "venueId", "返回场馆平均分和评价数量"),
        @("API-S01 / feedback-service（B主责）", "GET /api/stats/overview", "无；查询接口", "返回 totalReservations、totalVenues、checkinRate、avgScore"),
        @("API-S02 / feedback-service（B主责）", "GET /api/stats/reservation-trend", "days(1~90，默认7)", "返回预约趋势 categories/values"),
        @("API-S03 / feedback-service（B主责）", "GET /api/stats/venue-usage", "无", "返回各场馆预约量 categories/values"),
        @("API-S04 / feedback-service（B主责）", "GET /api/stats/score-distribution", "无", "返回1~5分评价数量 categories/values"),
        @("API-S05 / feedback-service（B主责）", "POST /api/stats/snapshot", "无；内部/测试触发", "按日期和场馆聚合，upsert stat_snapshot 并返回 statDate、venueCount")
    )
    if ($author -eq "A") {
        return @($userRows + $venueRows + $reservationRows + $feedbackRows)
    }
    return @($reservationRows + $feedbackRows + $userRows + $venueRows)
}

function Add-Chapter4([string]$author) {
    Add-Heading "4 详细设计与系统实现" 1 $true $true
    Add-Heading "4.1 核心业务流程与 UML 设计" 2 $true
    Add-Paragraph "本节严格按模板标题「4.1 核心业务流程与 UML 设计」组织。每个本人负责模块均提供核心业务流程图和 UML 时序图；公共 gateway-service 在 A、B 报告中均保留并标注「A主责、B协作」。图中标注状态转换、条件分支、异常路径和跨服务调用；PNG 图由实际 Controller、Service、Mapper、Feign 与配置绘制，绘图依据存于 docs/report-audit-20261216/diagrams/sources.md。"
    if ($author -eq "A") {
        Add-Heading "4.1.1 user-service（A主责，B协作）" 3
        Add-Paragraph "正文引用：user-service 的核心流程如图4-1-1所示，UML 时序如图4-2-1所示。流程覆盖注册唯一性、BCrypt、登录、status=1/0 状态转换、信用分原子扣减以及 venue-service/reservation-service 的 Feign 入站校验。"
        Register-Image (Join-Path $DiagramDir "user-flow.png") "图4-1-1 user-service 核心业务流程图" "图类型：核心业务流程图；对应模块：user-service；负责人：A主责，B协作；图说明：注册重复返回409、密码错误401、禁用403、信用分最低0；状态 status=1启用↔status=0禁用；venue/reservation通过Feign调用状态接口。"
        Register-Image (Join-Path $DiagramDir "user-sequence.png") "图4-2-1 user-service 核心业务 UML 设计图" "图类型：UML 时序图；对应模块：user-service；负责人：A主责，B协作；图说明：Client/Gateway→UserController→UserServiceImpl→SysUserMapper→MySQL，包含条件分支、异常返回与Feign跨服务入站。"

        Add-Heading "4.1.2 venue-service（A主责，B协作）" 3
        Add-Paragraph "正文引用：venue-service 的核心流程如图4-1-2所示，UML 时序如图4-2-2所示。流程覆盖发布审核、available/offline/locked/finished 状态转换、reservation-service 的 lock/unlock/finish 条件更新及并发异常。"
        Register-Image (Join-Path $DiagramDir "venue-flow.png") "图4-1-2 venue-service 核心业务流程图" "图类型：核心业务流程图；对应模块：venue-service；负责人：A主责，B协作；图说明：Feign用户状态校验、参数异常400、越权403、状态非法409；lock/unlock/finish使用带状态和预约单号条件的单条UPDATE；50并发仅1个成功。"
        Register-Image (Join-Path $DiagramDir "venue-sequence.png") "图4-2-2 venue-service 核心业务 UML 设计图" "图类型：UML 时序图；对应模块：venue-service；负责人：A主责，B协作；图说明：reservation-service调用lock/unlock/finish，VenueServiceImpl经VenueMapper执行条件UPDATE，并展示affectedRows=1/0及Feign用户状态/角色校验。"
    } else {
        Add-Heading "4.1.1 reservation-service（B主责，A协作）" 3
        Add-Paragraph "正文引用：reservation-service 的核心流程如图4-1-1所示，UML 时序如图4-2-1所示。流程覆盖预约创建、Feign 用户/场馆校验、条件锁定、保存失败补偿、状态机、终态保护与定时过期扫描。"
        Register-Image (Join-Path $DiagramDir "reservation-flow.png") "图4-1-1 reservation-service 核心业务流程图" "图类型：核心业务流程图；对应模块：reservation-service；负责人：B主责，A协作；图说明：信用不足403、自预约400、lock失败409、保存失败同单号补偿unlock；PENDING_AUDIT→APPROVED→CHECKED_IN→COMPLETED及CANCELLED终态保护；@Scheduled每60秒扫描。"
        Register-Image (Join-Path $DiagramDir "reservation-sequence.png") "图4-2-1 reservation-service 核心业务 UML 设计图" "图类型：UML 时序图；对应模块：reservation-service；负责人：B主责，A协作；图说明：Gateway→ReservationController→ReservationServiceImpl→UserClient/VenueClient/ReservationMapper→MySQL，展示跨服务调用、条件分支、INSERT异常补偿和结果回滚。"

        Add-Heading "4.1.2 feedback-service（B主责，A协作）" 3
        Add-Paragraph "正文引用：feedback-service 的核心流程如图4-1-2所示，UML 时序如图4-2-2所示。流程覆盖评价状态/预约人/分值/唯一性校验、Feign分页聚合、BUG-3分页上限修复和stat_snapshot幂等写入。"
        Register-Image (Join-Path $DiagramDir "feedback-flow.png") "图4-1-2 feedback-service 核心业务流程图" "图类型：核心业务流程图；对应模块：feedback-service；负责人：B主责，A协作；图说明：未完成409、非预约人403、score非法400、重复评价受uk_reservation_user约束；统计Feign PAGE_SIZE=100；快照ON DUPLICATE KEY UPDATE幂等。"
        Register-Image (Join-Path $DiagramDir "feedback-sequence.png") "图4-2-2 feedback-service 核心业务 UML 设计图" "图类型：UML 时序图；对应模块：feedback-service；负责人：B主责，A协作；图说明：Client→FeedbackController→FeedbackServiceImpl→ReservationClient/VenueClient/FeedbackMapper/MySQL，展示评价校验、Feign跨服务聚合、BUG-3回归与异常返回。"
    }

    Add-Heading "4.1.3 gateway-service（公共模块：A主责，B协作）" 3
    Add-Paragraph "正文引用：公共 gateway-service 的核心流程如图4-1-3所示，UML 时序如图4-2-3所示。该模块在 A、B 报告中均完整保留，A 主责实现与公共测试，B 协助复核 zqw151/yjx144 混合分组路由。"
    Register-Image (Join-Path $DiagramDir "gateway-flow.png") "图4-1-3 gateway-service 核心业务流程图" "图类型：核心业务流程图；对应模块：gateway-service（公共）；负责人：A主责，B协作；图说明：CORS预检、GlobalFilter、6条lb://路由、多分组发现zqw151/yjx144、404/503异常和请求状态转换。"
    Register-Image (Join-Path $DiagramDir "gateway-sequence.png") "图4-2-3 gateway-service 核心业务 UML 设计图" "图类型：UML 时序图；对应模块：gateway-service（公共）；负责人：A主责，B协作；图说明：Client→Gateway/CORS/GlobalFilter→LoadBalancer→MultiGroupDiscovery→Nacos→业务服务，包含OPTIONS分支与404/503异常。"

    Add-Paragraph "4.1 模块-UML 图对照表" $true $false
    Add-Table @("模块", "负责人/协作", "流程图", "UML图", "状态/分支/异常", "跨服务调用", "A报告", "B报告") @(
        @("user-service", "A主责/B协作", "有", "有", "注册/登录/status1↔0/信用扣减；409/401/403", "Gateway/Feign入站", "有", "无（A负责图；B保留表/接口协作说明）"),
        @("venue-service", "A主责/B协作", "有", "有", "PENDING→AVAILABLE/OFFLINE；AVAILABLE→LOCKED→FINISHED；403/409", "venue→user；reservation→venue", "有", "无（A负责图；B保留表/接口协作说明）"),
        @("reservation-service", "B主责/A协作", "有", "有", "创建/审核/签到/完成/取消/过期；400/403/409与补偿回滚", "reservation→user/venue", "无（B负责图；A保留表/接口协作说明）", "有"),
        @("feedback-service", "B主责/A协作", "有", "有", "未完成409/越权403/重复409/分页503；快照幂等", "feedback→reservation/venue", "无（B负责图；A保留表/接口协作说明）", "有"),
        @("gateway-service", "公共：A主责/B协作", "有", "有", "OPTIONS200/路径404/无实例503/转发状态", "Client→Gateway→Nacos→服务", "有", "有")
    ) @(1400, 1300, 700, 700, 2100, 1500, 600, 771) 13

    Add-Heading "4.2 REST 接口设计" 2 $true
    Add-Paragraph "下表逐项列出项目实际 Controller 接口。两份报告均完整保留全部接口并标注主责/协作；A 报告按用户、场馆、预约、评价统计排列，B 报告按预约、评价统计、用户、场馆排列。表中明确实际参数与鉴权现状，不把未实现的 JWT 写成已完成。"
    Add-Table @("接口编号/服务", "方法与路径", "参数及权限", "响应/业务规则") (Get-ApiRows $author) @(1900, 2850, 2300, 2021) 14
    if ($author -eq "A") {
        Add-Paragraph "核心接口 JSON 示例（用户注册，依据 UserRegisterDTO、UserVO 与真实业务异常）：" $true $false
        Add-CodeBlock @(
            "POST /api/users/register",
            "请求：",
            "{",
            '  "username": "student_new",',
            '  "password": "123456",',
            '  "realName": "张三",',
            '  "studentNo": "2026001",',
            '  "college": "计算机学院",',
            '  "phone": "13800138000",',
            '  "role": "STUDENT"',
            "}",
            "成功响应（password 不出现在 UserVO 中）：",
            '{"code":200,"message":"success","data":{"id":4,"username":"student_new",',
            ' "realName":"张三","studentNo":"2026001","college":"计算机学院",',
            ' "phone":"13800138000","role":"STUDENT","creditScore":100,"status":1,',
            ' "createTime":"2026-12-16T12:00:00","updateTime":"2026-12-16T12:00:00"}}',
            "重复注册错误响应：",
            '{"code":409,"message":"用户名已存在","data":null}'
        )
        Add-Paragraph "参数校验：Controller 使用 @Valid 与 jakarta.validation 注解；Service 补充唯一性、BCrypt、禁用状态等业务规则；GlobalExceptionHandler 统一把 BusinessException、参数校验异常和唯一键冲突转换为 Result<T>，错误码包括400、401、403、409、404等。"
    } else {
        Add-Paragraph "核心接口 JSON 示例（创建预约，依据 ReservationCreateDTO、ReservationVO 与真实联调输出）：" $true $false
        Add-CodeBlock @(
            "POST /api/reservations",
            "请求：",
            "{",
            '  "userId": 1,',
            '  "venueId": 3,',
            '  "startTime": "2027-05-01T09:00:00",',
            '  "endTime": "2027-05-01T11:30:00",',
            '  "participants": 50',
            "}",
            "成功响应：",
            '{"code":200,"message":"success","data":{"id":1,',
            ' "reservationNo":"RSV20261216...","userId":1,"venueId":3,',
            ' "venueName":"创新讲堂","feeSnapshot":180.00,',
            ' "status":"PENDING_AUDIT"}}',
            "场馆被锁定错误响应（真实联调输出格式）：",
            '{"code":409,"message":"场馆当前状态为 LOCKED，不可预约","data":null}'
        )
        Add-Paragraph "参数校验：Controller 使用 @Valid；ReservationServiceImpl 进一步校验用户启用与信用分、自预约、场馆状态和 lock 结果；Gateway 统一转发 Result<T>；BusinessException 与 GlobalExceptionHandler 返回400/403/409等业务码，Feign 失败执行补偿或回滚。"
    }

    Add-Heading "4.3 后端分层设计与关键实现" 2 $true
    if ($author -eq "A") {
        Add-Table @("设计内容", "类、方法或代码位置", "设计与实现说明") @(
            @("持久层：ORM、CRUD、通用接口", "user-service/.../mapper/SysUserMapper；venue-service/.../mapper/VenueMapper、VenueCategoryMapper；MybatisPlusConfig", "实体使用 @TableName/@TableId；Mapper 继承 BaseMapper；deductCredit 使用 @Update 原子扣分；lockVenue/unlockVenue/finishVenue 使用带状态/单号条件 UPDATE"),
            @("业务层：IoC/DI、Bean生命周期、Service接口", "UserServiceImpl；VenueServiceImpl；CategoryController→VenueService", "构造器注入 Mapper/Feign；接口与实现分离；用户唯一性/BCrypt/启禁用/信用分和场馆生命周期、归属校验集中在 Service；领域对象在方法内组装 VO"),
            @("AOP：切面、切点、通知", "user-service/.../aop/WebLogAspect；venue-service/.../aop/WebLogAspect；gateway-service/.../filter/RequestLogGlobalFilter", "@Aspect + @Around 切入 controller 包，记录 HTTP 方法、URI、耗时、异常并继续抛出；Gateway 公共日志过滤器记录链路耗时"),
            @("控制层：Controller 与 Service 交互", "UserController、VenueController、CategoryController", "@RestController + @Valid + @Tag/@Operation；只做参数接收、操作人解析与 Result 包装；不直接访问其他服务数据库"),
            @("权限、状态转换、异常与跨服务一致性", "BusinessException、GlobalExceptionHandler、UserClient、VenueServiceImpl、VenueMapper", "审核/修改/下架/删除通过 operatorId 调用 user-service 校验角色/归属；状态转换非法抛403/409；lock/unlock/finish 以条件 UPDATE 保证并发与补偿幂等")
        ) @(2200, 3000, 3871) 15
        Add-Paragraph "关键代码片段一：VenueMapper.lockVenue（单条条件 UPDATE，防并发超订）" $true $false
        Add-CodeBlock @(
            '@Update("""',
            "UPDATE venue",
            "SET status = 'LOCKED',",
            "    locked_reservation_no = #{reservationNo},",
            "    update_time = NOW()",
            "WHERE id = #{id}",
            "  AND status = 'AVAILABLE'",
            '""")',
            "int lockVenue(@Param(""id"") Long id, @Param(""reservationNo"") String reservationNo);"
        )
        Add-Paragraph "关键代码片段二：SysUserMapper.deductCredit（信用分最低为0）" $true $false
        Add-CodeBlock @(
            '@Update("""',
            "UPDATE sys_user",
            "SET credit_score = GREATEST(credit_score - #{points}, 0),",
            "    update_time = NOW()",
            "WHERE id = #{id}",
            '""")',
            "int deductCredit(@Param(""id"") Long id, @Param(""points"") int points);"
        )
        Add-Paragraph "代码位置：user-service/src/main/java/com/campus/user；venue-service/src/main/java/com/campus/venue；gateway-service/src/main/java/com/campus/gateway。上述实现直接支撑 F01、F02 以及预约链路的并发控制；没有把 B 模块代码冒充为 A 的独立实现。"
    } else {
        Add-Table @("设计内容", "类、方法或代码位置", "设计与实现说明") @(
            @("持久层：ORM、CRUD、通用接口", "feedback-service/.../mapper/FeedbackMapper、StatSnapshotMapper；reservation-service/.../mapper/ReservationMapper；MybatisPlusConfig", "ReservationMapper 通用 CRUD；Service 使用 LambdaQueryWrapper 组装条件分页；FeedbackMapper 聚合平均分/评价数/1~5分分布；StatSnapshotMapper.upsert 幂等写入"),
            @("业务层：IoC/DI、Bean生命周期、Service接口", "ReservationServiceImpl；FeedbackServiceImpl；StatsServiceImpl", "构造器注入 Mapper/Feign；ReservationServiceImpl 负责创建、状态机、补偿和过期扫描；StatsServiceImpl 分页聚合、PAGE_SIZE=100；FeedbackServiceImpl 校验预约状态与用户归属"),
            @("AOP：切面、切点、通知", "reservation-service/.../aop/WebLogAspect；feedback-service/.../aop/WebLogAspect；gateway-service/.../filter/RequestLogGlobalFilter", "@Aspect + @Around 切入 controller 包，记录方法、URI、耗时、异常；Gateway 公共过滤器记录转发耗时"),
            @("控制层：Controller 与 Service 交互", "ReservationController、FeedbackController、StatsController", "@RestController + @Valid + @Tag/@Operation；只做参数接收、操作人解析和 Result<T> 包装；不直接访问其他服务数据库"),
            @("权限、状态转换、异常与跨服务一致性", "ReservationServiceImpl、FeedbackServiceImpl、BusinessException、GlobalExceptionHandler、ReservationExpireTask", "状态机限制合法流转；用户/场馆通过 Feign 校验；保存失败用同预约单号unlock；远端失败回滚；评价唯一约束；分页失败返回503；定时扫描单批最多200条")
        ) @(2200, 3000, 3871) 15
        Add-Paragraph "关键代码片段一：ReservationExpireTask（实际使用 Spring @Scheduled，不是 Quartz）" $true $false
        Add-CodeBlock @(
            '@Scheduled(',
            '  fixedDelayString = "${reservation.expire-scan.fixed-delay-ms:60000}",',
            '  initialDelayString = "${reservation.expire-scan.initial-delay-ms:30000}"',
            ")",
            "public void scanExpiredReservations() {",
            "  int cancelledCount = reservationService.expireScan();",
            "  ...",
            "}"
        )
        Add-Paragraph "关键代码片段二：StatSnapshotMapper.upsert（依赖 uk_date_venue 幂等写入）" $true $false
        Add-CodeBlock @(
            "INSERT INTO stat_snapshot",
            "  (stat_date, venue_id, reservation_count, checkin_count, avg_score, create_time)",
            "VALUES",
            "  (#{snapshot.statDate}, #{snapshot.venueId}, #{snapshot.reservationCount},",
            "   #{snapshot.checkinCount}, #{snapshot.avgScore}, NOW())",
            "ON DUPLICATE KEY UPDATE",
            "  reservation_count = #{snapshot.reservationCount},",
            "  checkin_count = #{snapshot.checkinCount},",
            "  avg_score = #{snapshot.avgScore},",
            "  create_time = NOW()"
        )
        Add-Paragraph "代码位置：reservation-service/src/main/java/com/campus/reservation；feedback-service/src/main/java/com/campus/feedback；gateway-service/src/main/java/com/campus/gateway。上述实现直接支撑 F03、F04；A 模块的用户/场馆表与接口是 B 的跨服务依赖，不作为 B 独立业务实现主张。"
    }

    Add-Heading "4.4 表现层设计与实现" 2 $true
    if ($author -eq "A") {
        Add-Paragraph "本项目未开发 Vue/Element Plus 页面，也没有 Node.js 前端代理。实际表现层由 Springdoc OpenAPI 2.3.0 Swagger UI、经由 Gateway 的 HTTP JSON 调用以及自动化脚本文本输出组成。user-service Swagger 地址为 http://127.0.0.1:8081/swagger-ui/index.html，venue-service Swagger 地址为 http://127.0.0.1:8082/swagger-ui/index.html。"
        Add-Paragraph "用户操作流程为：通过 Swagger 或 HTTP 客户端提交 JSON 请求 → Gateway 按 /api/users、/api/venues、/api/categories 路由 → 业务服务返回 Result<T> → 前端/脚本按 code、message、data 处理成功和异常。A 负责的界面证据包括 user-service Swagger、venue-service Swagger、Gateway 用户状态响应和 Gateway 场馆响应，均见附录 A。"
    } else {
        Add-Paragraph "本项目未开发 Vue/Element Plus 页面，也没有 Node.js 前端代理。实际表现层由 Springdoc OpenAPI 2.3.0 Swagger UI、经由 Gateway 的 HTTP JSON 调用以及统计接口输出的 ECharts categories/values JSON 组成。reservation-service Swagger 地址为 http://127.0.0.1:8083/swagger-ui/index.html，feedback-service Swagger 地址为 http://127.0.0.1:8084/swagger-ui/index.html。"
        Add-Paragraph "用户操作流程为：通过 Swagger 或 HTTP 客户端提交 JSON 请求 → Gateway 按 /api/reservations、/api/feedback、/api/stats 路由 → reservation/feedback 服务返回 Result<T> → 调用方按 code、message、data 处理成功和异常；统计接口返回 categories/values 供 ECharts 直接消费。B 负责的界面证据包括预约/评价 Swagger、Gateway 预约详情响应和统计概览响应，均见附录 B。"
    }

    Add-Heading "4.5 Quartz 定时任务与 ECharts 数据统计" 2 $true
    Add-Table @("实现项", "应用场景、关键设计", "运行证据/代码位置") @(
        @("Quartz 定时任务（本项目未引入 Quartz）", "实际使用 Spring @Scheduled：ReservationExpireTask 默认启动后30秒执行、之后每60秒扫描；PENDING_AUDIT 超30分钟或 APPROVED 超30分钟自动取消并调用 venue unlock，单批最多200条。B 主责，A 协作复核跨服务解锁。", "reservation-service/.../task/ReservationExpireTask.java；application.yml 的 reservation.expire-scan/timeout；public-integration-yjx144-20261216/integration-results.json 中 Spring @Scheduled 检查；B 5.2 表/图4-1-1"),
        @("ECharts 数据统计", "feedback-service StatsController 提供 overview、reservation-trend、venue-usage、score-distribution；StatsServiceImpl 通过 Feign 分页拉取预约/场馆并本地聚合，PAGE_SIZE=100；stat_snapshot 使用 uk_date_venue 幂等 upsert；返回 categories/values。B 主责，A 协作复核公共调用。", "feedback-service/.../controller/StatsController.java；StatsServiceImpl.java；FeedbackMapper/StatSnapshotMapper；BUG-3 回归；b-runtime-screenshots-20261216/screenshots/gateway-stats-overview-response.png")
    ) @(2200, 4400, 2471) 15
    Add-Paragraph "定时与统计口径与本项目实际一致：项目没有 Quartz Cron 配置，故不填写虚假 Cron 表达式；本项目也没有 Vue/ECharts 页面文件，故 ECharts 证据是后端可直接消费的 categories/values JSON，而不是虚构的前端图表截图。预约过期任务与统计聚合的跨服务数据均由 Feign 获取，不建立跨库外键。"

    Add-Heading "4.6 关键代码与运行效果" 2
    if ($author -eq "A") {
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\a-runtime-screenshots-20261216\screenshots\user-service-swagger.png") "图4-3 本人负责功能运行效果" "图类型：接口运行截图；对应模块：user-service；负责人：A；图说明：2026-12-16 13:11:02真实Swagger页面，展示用户注册、登录、资料、状态、信用分和分页接口，对应API-U01~API-U08。"
        Add-Paragraph "运行效果说明：图4-3展示 A 主责的 user-service Swagger UI；venue-service Swagger、Gateway 用户/场馆真实响应与 JMeter 记录见附录 A。代码实现以 VenueMapper 条件 UPDATE、SysUserMapper 原子扣分、多分组配置为关键点；UT-A01~UT-A08 与公共68项联调均通过。"
    } else {
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\b-runtime-screenshots-20261216\screenshots\reservation-service-swagger.png") "图4-3 本人负责功能运行效果" "图类型：接口运行截图；对应模块：reservation-service；负责人：B；图说明：2026-12-16 12:58:10真实Swagger页面，展示预约创建、查询、审核、签到、完成、取消、手动过期扫描与详情接口，对应API-R01~API-R08。"
        Add-Paragraph "运行效果说明：图4-3展示 B 主责的 reservation-service Swagger UI；feedback-service Swagger、Gateway 预约详情/统计概览真实响应见附录 B。代码实现以预约补偿、状态机、Spring @Scheduled 和快照 upsert 为关键点；UT-B01~UT-B10 与公共68项联调均通过。"
    }
}

function Add-Chapter5([string]$author) {
    Add-Heading "5 系统测试与结果分析" 1 $false $true
    Add-Heading "5.1 测试环境与测试策略" 2
    Add-Paragraph "真实测试环境：Windows 11、Oracle OpenJDK 17.0.12、Maven 3.9.5、Spring Boot 3.2.4、Spring Cloud 2023.0.1、Spring Cloud Alibaba 2023.0.1.0、MyBatis-Plus 3.5.5、MySQL 8.0.34、Nacos 2.3.2 standalone、Apache JMeter 5.6.3、禅道22.7。数据来源为 sql/campus_venue_init.sql 初始化脚本。"
    Add-Paragraph "测试策略：① JUnit 5 + Mockito 单元测试，隔离 Mapper 与 Feign；② Swagger/HttpClient 接口验证，核对 Result<T>、参数、权限和异常码；③ 启动 Nacos、MySQL 与5个 JAR 执行68项端到端联调，覆盖正常、异常、边界、并发和跨服务补偿；④ JMeter 场馆分页100请求压测；⑤ 禅道22.7记录24条用例和真实缺陷回归。"
    if ($author -eq "A") {
        Add-Paragraph "A（账号 zqw565）的独立测试范围：user-service、venue-service 共8项 JUnit；主执行公共68项联调；重点核对用户唯一性、登录状态、信用分、场馆生命周期、RBAC/归属校验、lock/unlock/finish 条件和50并发原子锁。"
    } else {
        Add-Paragraph "B（账号 yjx144）的独立测试范围：reservation-service、feedback-service 共10项 JUnit；辅助复核公共68项联调；重点核对预约状态机、保存失败补偿、终态保护、过期扫描、评价防重复、Feign分页聚合、统计与快照幂等，并独立执行预约/统计JMeter压测。"
    }

    Add-Heading "5.2 单元测试与接口、集成测试记录" 2
    $unitRows = if ($author -eq "A") {
        @(
            @("UT-A01 单元", "UserServiceTest.tc01_registerSuccess", "合法注册 DTO，唯一性统计为0", "返回脱敏 VO；密码 BCrypt；creditScore=100、status=1", "断言全部通过", "通过"),
            @("UT-A02 单元", "UserServiceTest.tc02_duplicateUsernameFails", "用户名已存在", "抛出 BusinessException(409)，不执行 insert", "抛出预期异常", "通过"),
            @("UT-A03 单元", "UserServiceTest.tc02_duplicateStudentNoFails", "学号已存在", "抛出 BusinessException(409)，不执行 insert", "抛出预期异常", "通过"),
            @("UT-A04 单元/异常", "UserServiceTest.tc03_wrongPasswordLoginFails", "用户名存在、密码错误", "返回401密码错误", "抛出预期业务异常", "通过"),
            @("UT-A05 单元", "VenueServiceTest.tc04_createVenueSuccess", "启用用户发布合法场馆", "保存成功，状态 PENDING_AUDIT，费用正确", "VO 状态/费用断言通过", "通过"),
            @("UT-A06 单元/边界", "VenueServiceTest.tc05_invalidCapacityFails", "capacity=0", "参数校验失败，不调用用户 Feign", "抛出容量业务异常", "通过"),
            @("UT-A07 单元/边界", "VenueServiceTest.tc05_negativeFeeFails", "fee=-0.01", "费用非法业务异常", "抛出费用业务异常", "通过"),
            @("UT-A08 单元", "VenueServiceTest.tc06_adminAuditPass", "管理员审核 PENDING_AUDIT 场馆，pass=true", "状态更新为 AVAILABLE", "状态断言通过", "通过"),
            @("API-A01 接口", "POST /api/users/register", "有效注册 DTO，经 Gateway 到 user-service", "code=200，返回脱敏 UserVO，creditScore=100", "联调检查通过", "通过"),
            @("API-A02 接口", "POST /api/venues", "teacher1 发布合法场馆，经 Gateway 到 venue-service", "code=200，status=PENDING_AUDIT", "联调检查通过", "通过")
        )
    } else {
        @(
            @("UT-B01 单元", "ReservationServiceTest.tc07_createReservationSuccess", "用户信用100、场馆可用且 lock 返回 true", "保存 PENDING_AUDIT 预约，feeSnapshot=120.00，并调用 lock", "断言通过", "通过"),
            @("UT-B02 单元/异常", "ReservationServiceTest.tc08_cannotReserveOwnVenue", "userId 等于 venue.publisherId", "拒绝预约，不调用 lock", "抛出预期异常", "通过"),
            @("UT-B03 单元/异常", "ReservationServiceTest.tc09_lowCreditCannotReserve", "creditScore=59", "拒绝预约，不访问场馆服务", "抛出信用分异常", "通过"),
            @("UT-B04 单元", "ReservationServiceTest.tc10_auditPassAndCheckin", "管理员审核通过，预约人签到", "PENDING_AUDIT→APPROVED→CHECKED_IN", "状态断言通过", "通过"),
            @("UT-B05 单元", "ReservationServiceTest.tc11_completeReservationFinishesVenue", "CHECKED_IN，venue finish 返回 true", "预约 COMPLETED 并调用 finish", "状态/Feign 断言通过", "通过"),
            @("UT-B06 单元", "ReservationServiceTest.tc12_cancelReservationUnlocksVenue", "APPROVED，unlock 返回 true", "预约 CANCELLED 并调用 unlock", "状态/Feign 断言通过", "通过"),
            @("UT-B07 单元/补偿", "ReservationServiceTest.createFailureCompensatesLock", "lock 成功，ReservationMapper.insert 抛异常", "使用同一 reservationNo 调用 unlock 补偿", "Feign 补偿断言通过", "通过"),
            @("UT-B08 单元/异常", "FeedbackServiceTest.tc13_feedbackOnUnfinishedReservationFails", "预约状态 APPROVED", "拒绝评价，不执行 insert", "抛出业务异常", "通过"),
            @("UT-B09 单元", "FeedbackServiceTest.tc14_feedbackOnCompletedReservationSucceeds", "COMPLETED、userId 匹配、无重复评价", "保存成功，venueId 取预约详情", "VO 字段断言通过", "通过"),
            @("UT-B10 单元", "StatsServiceTest.tc15_overviewReturnsEchartsFriendlyData", "1条 COMPLETED 预约、1个场馆、平均分4.50", "totalReservations=1、totalVenues=1、checkinRate=100.0、avgScore=4.50", "VO/JSON 断言通过", "通过"),
            @("API-B01 接口", "POST /api/reservations", "student1 预约可用场馆，经 Gateway 到 reservation-service", "code=200，PENDING_AUDIT，feeSnapshot=188.50，场馆 LOCKED", "联调检查通过", "通过"),
            @("API-B02 接口", "POST /api/feedback", "已完成预约提交 score=5 评价", "code=200，返回 FeedbackVO", "联调检查通过", "通过")
        )
    }
    $publicRows = @(
        @("IT01 集成", "登录、注册与信用分扣减", "student1/teacher1/admin 登录；注册新用户；扣减50信用分", "登录成功；新用户默认100，扣减后50", "检查通过", "通过"),
        @("IT02 集成", "预约全链路与统计/快照", "发布→审核→预约→审核→签到→完成→评价→统计/快照", "状态/费用快照正确；平均分5.00；ECharts 结构与快照完整", "检查通过", "通过"),
        @("IT03 集成/异常", "自预约、低信用、重复评价、未完成评价与取消", "非法请求、重复评价POST、未完成预约评价、取消第二预约", "返回400/403/409；取消后场馆恢复 AVAILABLE", "检查通过", "通过"),
        @("IT04 集成/并发", "50并发场馆原子锁定", "50个并发 PUT lock 请求访问同一 AVAILABLE 场馆", "仅1个成功，锁定单号匹配并可安全解锁", "successCount=1, unlock=true", "通过"),
        @("IT05 集成/权限与生命周期", "用户禁用、场馆生命周期、角色与归属校验", "管理员禁用/启用；禁用用户发布/预约；分类新增查询；场馆修改/审核拒绝/下架/删除；越权操作", "禁用用户被拒绝；状态严格转换；越权403；删除后404", "检查通过", "通过"),
        @("IT06 集成/定时与终态", "审核拒绝、终态保护、真实 @Scheduled 过期扫描", "管理员拒绝预约；终态再次操作；创建过去时间预约并批准，等待任务扫描", "拒绝后解锁；终态变更409；定时任务自动 CANCELLED 并释放场馆", "waitSeconds=8，场馆 AVAILABLE", "通过")
    )
    Add-Table @("编号及类型", "测试对象/需求", "输入及操作", "预期结果", "实际结果", "结论") @($unitRows + $publicRows) @(1100, 1850, 2200, 1900, 1250, 771) 13
    Add-Paragraph "单元测试证据：A（账号 zqw565）于2026-12-16 19:08:17—19:08:37执行 user-service/venue-service 8项全部通过，日志 docs/test-evidence/account-rerun-20261216/rerun-A-unit-zqw565.log；B（账号 yjx144）于20:27:23—20:27:30执行 reservation-service/feedback-service 10项全部通过，日志 docs/test-evidence/account-rerun-20261216/rerun-B-unit-yjx144.log；账号执行汇总见 account-test-summary.json。接口与集成证据：docs/test-evidence/public-integration-yjx144-20261216/integration-results.json、role-execution-audit.json、nacos-group-verification.json；2026-12-16 12:47:40—12:48:54共68项全部通过，失败0；B（yjx144）复核记录见 docs/test-evidence/account-rerun-20261216/public-integration-b-review-yjx144.json，68/68通过。"

    Add-Heading "5.3 JMeter 压力测试" 2 $true
    Add-Table @("场景/接口", "并发及持续时间", "吞吐量（请求/s）", "平均/P95（ms）", "错误率（%）") @(
        @("GET /api/venues?page=1&size=10（A主责场馆接口，B协作复核）", "50线程，5秒 Ramp-Up，2次循环，共100请求", "20.59 请求/s", "平均 71.52 / P95 605.90 ms", "0.00%"),
        @("GET /api/reservations?page=1&size=10（reservation-service，B主责，账号 yjx144）", "50线程，5秒 Ramp-Up，2次循环，共100请求", "20.57 请求/s", "平均 12.77 / P95 17 ms", "0.00%"),
        @("GET /api/stats/overview（feedback-service，B主责，账号 yjx144）", "50线程，5秒 Ramp-Up，2次循环，共100请求", "20.49 请求/s", "平均 27.09 / P95 34 ms", "0.00%"),
        @("PUT /api/venues/{id}/lock 并发验证（A主责，B协作）", "50并发同步请求，单轮", "—", "—", "1成功 / 49冲突（符合预期）")
    ) @(3200, 2200, 1200, 1600, 871) 14
    Add-Paragraph "JMeter 脚本与证据：A（zqw565）场馆压测使用 docs/jmeter/venue-load-test.jmx，记录为2026-12-15真实历史测试，本次未重跑并保留原日期；B（yjx144）于2026-12-16真实执行 docs/jmeter/reservation-load-test.jmx 与 docs/jmeter/stats-overview-load-test.jmx，原始JTL、summary与HTML报告压缩包见 docs/test-evidence/jmeter-b-20261216/。50并发锁由2026-12-16公共联调实际复核，successCount=1、unlock=true。"
    Add-Paragraph "性能分析：场馆历史压测平均71.52ms、P95 605.90ms、错误率0%；B新增预约分页压测平均12.77ms、P95 17ms、吞吐20.57请求/s；统计概览压测平均27.09ms、P95 34ms、吞吐20.49请求/s，两项均100请求、0错误。统计概览经过Gateway与feedback-service Feign聚合，耗时高于直接预约分页符合其跨服务聚合路径；所有场景均满足JMX中的HTTP200、业务code=200和3000ms响应时间断言。"

    Add-Heading "5.4 禅道缺陷跟踪与回归测试" 2 $true
    Add-Table @("缺陷编号/关联用例", "现象及复现", "定位原因", "修复措施", "回归结果/状态") @(
        @("BUG-3 / UT-TC15、IT02（B主责，A协作）", "/api/stats/overview 返回503预约服务统计聚合失败", "StatsServiceImpl.PAGE_SIZE=500 超过预约/场馆分页 @Max(100)", "PAGE_SIZE 调整为100，保留分页循环聚合，更新 StatsServiceTest", "已解决；68/68联调通过，统计接口200"),
        @("BUG-4 / IT05、IT06（A主责，B协作）", "Gateway actuator 可访问但 /actuator/gateway/routes 返回404", "Gateway 4.1.2 的 management.endpoint.gateway.enabled 默认 false", "application.yml 显式启用 gateway endpoint 并暴露 gateway", "已解决；6条 lb:// 路由可见，CORS预检200"),
        @("DEV-01 / 工程配置（公共，A主责/B协作）", "IDEA 未正确识别5个 Maven 子模块和 Java 17/Lombok", "缺少 modules.xml/子模块 .iml，外部缓存沿用初始配置", "补齐 modules.xml、.iml、JDK17/Lombok/UTF-8 配置并重载", "回归通过；项目恢复多模块识别")
    ) @(1800, 2100, 2000, 1900, 1271) 14
    Register-Image (Join-Path $ProjectRoot "docs\test-evidence\screenshots\zentao-bug-detail.png") "图5-1 缺陷跟踪或回归过程证据" "图类型：禅道缺陷详情真实截图；对应项目：公共测试；负责人：A主责/B协作；图说明：2026-12-15 22:16:30禅道22.7中BUG-3真实记录，包含复现、根因、PAGE_SIZE 500→100和回归说明；另有BUG-4与DEV-01记录，均见历史证据。"
    Add-Paragraph "禅道22.7证据位于 docs/test-evidence/zentao-results.json、zentao-manifest.json 和 screenshots/zentao-*.png。缺陷按主责记录：BUG-3 为 B 的统计模块问题、A 协作回归；BUG-4 为 A 主责的公共网关问题、B 协作复核；DEV-01 为公共工程配置问题。历史截图保留原执行日期，不冒充2026-12-16新执行结果。"

    Add-Heading "5.5 测试结论与结果分析" 2
    Add-Table @("计划用例数", "实际执行数", "通过数", "失败数", "未执行数") @(
        @("24", "24", "24", "0", "0")
    ) @(1700, 1700, 1700, 1700, 2271) 17
    if ($author -eq "A") {
        Add-Paragraph "测试结论：禅道24项用例全部通过；A（zqw565）8项与B（yjx144）10项 JUnit 均独立重跑通过；公共68项端到端检查全部通过并由B复核；Nacos 混合分组下 user/venue/gateway 注册与跨组调用通过；B预约/统计JMeter均0错误。A负责的用户、场馆和公共基础设施未发现遗留缺陷。B账号yjx144实际提交为 2af5b6037e78eb917a48928c2627121cdcc9798f（feature/yjx144-b-tests）；仍待人工填写真实姓名学号。"
    } else {
        Add-Paragraph "测试结论：禅道24项用例全部通过；B（yjx144）独立执行10项 JUnit、A（zqw565）独立执行8项 JUnit，均通过；公共68项端到端检查全部通过，B复核68/68；reservation/feedback 在 yjx144、Gateway 多分组发现正常；B（yjx144）独立执行预约分页与统计概览JMeter，均100请求、0错误，BUG-3回归通过。B负责的预约、评价统计未发现遗留缺陷。B账号yjx144实际提交为 2af5b6037e78eb917a48928c2627121cdcc9798f（feature/yjx144-b-tests）；仍待人工填写真实姓名学号。"
    }
}

function Add-CommonChapter6([string]$author) {
    Add-Heading "6 部署与运行说明" 1 $false $true
    Add-Heading "6.1 部署环境及关键配置" 2
    Add-Table @("组件/服务", "版本、端口", "配置文件及关键配置") @(
        @("JDK / Maven / 数据库", "JDK 17.0.12；Maven 3.9.5（要求3.8+，Wrapper 3.9.9）；MySQL 8.0.34", "pom.xml 的 java.version/maven.compiler.release；4个逻辑库 URL 分别指向 campus_user、campus_venue、campus_reservation、campus_feedback；MYSQL_USERNAME/MYSQL_PASSWORD 通过环境变量注入"),
        @("Nacos / 网关", "Nacos 2.3.2，127.0.0.1:8848；gateway-service :8080", "各 application.yml 的 server-addr、namespace、group；A/网关 zqw151，B yjx144；Gateway 通过 MultiGroupReactiveDiscoveryClient 查询 zqw151,yjx144；6条 lb:// 路由、globalcors、RequestLogGlobalFilter、gateway actuator 已启用"),
        @("业务微服务（分别填写）", "user :8081（zqw151）；venue :8082（zqw151）；reservation :8083（yjx144）；feedback :8084（yjx144）", "每个服务独立数据源、MyBatis-Plus 驼峰映射、Feign 3000/5000ms、Swagger UI；reservation 配置 expire-scan fixed-delay=60000ms、initial-delay=30000ms；B 服务发现组 yjx144,zqw151"),
        @("Node.js / 前端", "未使用", "项目未开发 Vue/Element Plus 页面，也没有 frontend/vite 配置；表现层采用 Swagger UI、HTTP JSON 与 ECharts 数据接口，因此无前端代理配置"),
        @("其他依赖", "Spring Security Crypto；Springdoc 2.3.0；Lombok；JUnit 5/Mockito；Apache JMeter 5.6.3", "BCrypt 密码哈希；OpenAPI 文档；编译样板简化；测试与压测；禅道22.7用于项目测试记录")
    ) @(1800, 3000, 4271) 15

    Add-Heading "6.2 初始化及启动顺序" 2
    Add-Table @("步骤", "操作内容", "命令/脚本或验证方式") @(
        @("1", "准备 JDK 17、Maven 3.8+、MySQL 8.0、Nacos 2.x，检查端口 3306/8848/8080~8084", "java -version；mvn -version；端口占用检查"),
        @("2", "启动 Nacos standalone 模式", "D:\nacos-server-2.3.2\nacos\bin\startup.cmd -m standalone；访问 http://127.0.0.1:8848/nacos"),
        @("3", "初始化4个逻辑库和6张表、样例账号与场馆", "执行 sql/campus_venue_init.sql；确认3个初始账号、4个分类、2个样例场馆"),
        @("4", "设置数据库环境变量并编译打包", "$env:MYSQL_USERNAME='root'; $env:MYSQL_PASSWORD='实际密码'; mvn clean package；生成5个可执行 JAR，18项单元测试通过"),
        @("5", "按依赖顺序启动业务服务", "依次启动 user-service、venue-service、reservation-service、feedback-service；确认 /actuator/health=UP；Nacos 分组为 zqw151/yjx144"),
        @("6", "启动 gateway-service 并验证公共入口", "访问 /actuator/health=UP、/actuator/gateway/routes（6条）、Swagger UI；执行 docs/test-tools/RunPublicIntegrationRerun.ps1 或 HttpClient 联调")
    ) @(700, 3500, 4871) 15

    Add-Heading "6.3 运行验证与问题处理" 2
    Add-Paragraph "运行验证包括：① Nacos 中 user-service、venue-service、gateway-service 注册在 zqw151，reservation-service、feedback-service 注册在 yjx144，各1个健康实例；② Gateway 6条 lb:// 路由均可加载，CORS OPTIONS 返回200；③ 68项公共联调全部通过；④ A、B 补充联调批次均68/68通过并抓取真实 Swagger、Gateway JSON 响应。"
    Register-Image (Join-Path $ProjectRoot "docs\test-evidence\public-integration-yjx144-20261216\nacos-services-yjx144-20261216.png") "图6-1 系统部署运行验证" "图类型：部署运行截图；对应模块：公共 Nacos 服务治理；负责人：A主责，B协作；图说明：2026-12-16 12:48:53真实Nacos 2.3.2服务列表，zqw151分组含user-service、venue-service、gateway-service，yjx144分组含reservation-service、feedback-service，每个服务1个健康实例。"
    Add-Paragraph "常见问题处理：端口占用先停止旧实例；Nacos 2.x除8848外需保证9848 gRPC端口可访问；数据库连接通过环境变量注入，不在源码保存密码；Gateway基于WebFlux，不应引入spring-boot-starter-web；混合分组下需同时配置注册组和多分组查询列表；统计聚合 PAGE_SIZE 不得超过上游 @Max(100)，否则会重现 BUG-3。"
}

function Add-Chapter7([string]$author) {
    Add-Heading "7 团队协作与个人贡献" 1 $false $true
    Add-Heading "7.1 小组分工" 2
    Add-Table @("成员姓名/学号", "负责模块", "独立工作内容", "成果/证据位置") @(
        @("制作者 A（账号 zqw565，姓名/学号待确认）", "user-service、venue-service；公共测试主执行；Gateway 公共治理主责", "用户/场馆数据库、Mapper、Service、Controller、Feign 入站校验、条件锁、模块测试、公共68项联调、Nacos分组与A截图", "account-rerun-20261216/rerun-A-unit-zqw565.log；public-integration-yjx144-20261216；a-runtime-screenshots-20261216；附录A"),
        @("制作者 B（账号 yjx144，姓名/学号待确认）", "reservation-service、feedback-service；公共测试辅助复核；B服务分组与多分组发现", "预约状态机与补偿、@Scheduled过期扫描、评价与统计、快照幂等、10项模块测试、B账号JMeter、BUG-3回归、B截图", "account-rerun-20261216/rerun-B-unit-yjx144.log；jmeter-b-20261216；b-runtime-screenshots-20261216；附录B"),
        @("公共协作（A主责，B协作）", "gateway-service、Nacos双分组、公共联调与部署验证", "A负责Gateway多分组响应式发现、Nacos验证、环境与归档；B负责两个B服务注册yjx144和多分组发现并协助复核", "public-integration-yjx144-20261216/integration-results.json；nacos-group-verification.json；各服务application.yml")
    ) @(1900, 2300, 3400, 1471) 14
    Add-Paragraph "分工说明：本项目按两人协作拆分，A、B 各有独立业务模块与独立测试；公共内容在两份报告中都保留，并明确主责/协作。真实姓名、学号未提供，标注待确认，不虚构成员信息。"

    Add-Heading "7.2 Git 版本管理与协作记录" 2 $true
    Add-Paragraph "既有项目文档记录的 GitHub 仓库为 https://github.com/zqw565/campus-venue-parent ，默认分支 main。A 的账号为 zqw565，此前仓库提交与测试使用该账号；B 的账号为 yjx144，2026-12-16 独立完成 B 模块10项单元测试、B预约/统计JMeter压测并复核公共68项结果，并在新分支 feature/yjx144-b-tests 实际提交 2af5b6037e78eb917a48928c2627121cdcc9798f。当前未创建/合并 PR，等待 A 审核后决定是否合并 main。"
    Add-Table @("日期", "分支/提交 ID", "本人操作及内容", "证据或关联任务") @(
        @("2026-12-15", "main / 24d428f", "A（zqw565）历史提交：初始化 README", "https://github.com/zqw565/campus-venue-parent/commit/24d428f"),
        @("2026-12-15", "main / a9f5aa5", "A（zqw565）历史提交：上传微服务源码、配置、SQL与测试", "https://github.com/zqw565/campus-venue-parent/commit/a9f5aa5"),
        @("2026-12-15", "main / f61af1c", "A（zqw565）历史提交：提交报告、联调结果与JMeter证据", "https://github.com/zqw565/campus-venue-parent/commit/f61af1c"),
        @("2026-12-15", "main / 19c2aad", "A（zqw565）历史提交：扩充68项真实联调", "https://github.com/zqw565/campus-venue-parent/commit/19c2aad"),
        @("2026-12-15", "main / 3df989c", "A（zqw565）历史提交：补充禅道测试与缺陷回归证据", "https://github.com/zqw565/campus-venue-parent/commit/3df989c"),
        @("2026-12-16", "feature/yjx144-b-tests / 2af5b60", "B（yjx144）实际提交：B模块分组配置、B报告、单元测试/JMeter证据与审计材料", "https://github.com/zqw565/campus-venue-parent/commit/2af5b6037e78eb917a48928c2627121cdcc9798f")
    ) @(1300, 1800, 3800, 2171) 14
    Add-Paragraph "账号与同步说明：A=zqw565，B=yjx144。现有 main 历史归 A；B 已在 feature/yjx144-b-tests 提交 2af5b60，包含 B 模块代码/配置、B 报告、10项单元测试证据、B复核记录、两项JMeter证据和审计材料；PR/合并冲突记录尚未创建，待 A 审核。分支/提交归属已由 GitHub API 核验，未虚构记录。"

    Add-Heading "7.3 本人工作量及成果核验" 2 $true
    if ($author -eq "A") {
        Add-Table @("个人模块/任务", "设计或代码位置", "测试/提交证据", "完成状态") @(
            @("用户服务（A主责，账号zqw565）", "user-service/src/main/java/com/campus/user；campus_user.sys_user", "UserServiceTest 4项；rerun-A-unit-zqw565.log；用户Swagger与Gateway用户响应截图", "已完成；姓名/学号待确认"),
            @("场馆服务（A主责）", "venue-service/src/main/java/com/campus/venue；VenueMapper 条件 UPDATE", "VenueServiceTest 4项；UT-A05~A08；50并发lock；venue Swagger/JMeter", "已完成"),
            @("Gateway与Nacos公共治理（A主责，B协作）", "gateway-service/.../config/MultiGroupReactiveDiscoveryConfiguration；RequestLogGlobalFilter；Gateway routes", "6条路由；zqw151/yjx144分组验证；公共68/68；图4-1-3、图4-2-3、图6-1", "已完成"),
            @("公共联调与测试归档（A主执行，B辅助）", "docs/test-tools/RunPublicIntegrationRerun.ps1；public-integration-yjx144-20261216；a-runtime-screenshots-20261216", "A 8项+B 10项账号独立重跑；68/68联调及B复核记录；Nacos双分组证据；附录A真实截图", "已完成；B提交2af5b60")
        ) @(2100, 3000, 2700, 1271) 14
        Add-Paragraph "A 的工作量集中在用户、场馆、Gateway公共治理与公共测试主执行。A 报告保留了 B 负责模块的数据库表、接口、公共测试和测试缺陷，以体现真实团队协作；B 的独立单元测试和业务实现不被写成 A 的个人原创成果。"
    } else {
        Add-Table @("个人模块/任务", "设计或代码位置", "测试/提交证据", "完成状态") @(
            @("预约服务（B主责，账号yjx144）", "reservation-service/src/main/java/com/campus/reservation；ReservationServiceImpl/ReservationExpireTask", "ReservationServiceTest 7项；rerun-B-unit-yjx144.log；预约JMeter 100请求0错误；68项联调预约闭环/补偿/过期扫描", "已完成；姓名/学号待确认"),
            @("评价统计服务（B主责，账号yjx144）", "feedback-service/src/main/java/com/campus/feedback；FeedbackMapper/StatSnapshotMapper/StatsServiceImpl", "FeedbackServiceTest 2项、StatsServiceTest 1项；rerun-B-unit-yjx144.log；统计JMeter 100请求0错误；BUG-3回归", "已完成"),
            @("B服务Nacos分组与公共测试协作（B主责配置，A协助验证）", "reservation/feedback 的 MultiGroupNacosDiscoveryConfiguration；application.yml yjx144", "yjx144注册与yjx144,zqw151多分组发现；B(yjx144)复核公共68/68；图4-1-1/4-2-1/4-1-2/4-2-2", "已完成"),
            @("测试证据与文档协作（B独立测试，A主执行公共联调）", "docs/test-evidence/account-rerun-20261216；docs/test-evidence/jmeter-b-20261216；b-runtime-screenshots-20261216", "B 10项JUnit；B两项JMeter JTL/HTML压缩包/summary；68/68复核；预约/评价Swagger与Gateway响应截图", "已完成；提交2af5b60（feature/yjx144-b-tests）")
        ) @(2100, 3000, 2700, 1271) 14
        Add-Paragraph "B 的工作量集中在预约、评价统计、B服务分组适配和公共测试辅助复核。B 报告保留了 A 负责模块的数据库表、接口、公共测试和缺陷，以体现真实团队协作；A 的独立单元测试和业务实现不被写成 B 的个人原创成果。"
    }
}

function Add-Chapter8([string]$author) {
    Add-Heading "8 创新实践、个人总结与参考文献" 1 $false $true
    Add-Heading "8.1 创新性与工程实践价值" 2
    if ($author -eq "A") {
        Add-Paragraphs @(
            "第一，场馆锁定使用单条条件 UPDATE（WHERE status='AVAILABLE'），配合 locked_reservation_no 记录锁定归属，避免先查后改的并发窗口；50并发实测仅1个成功，成功单号可安全解锁。",
            "第二，用户密码采用 BCrypt 单向哈希，VO 不输出密码；信用分通过 GREATEST(credit_score-points,0) 原子扣减，保证不低于0。",
            "第三，针对 Nacos 混合分组，Gateway 实现 MultiGroupReactiveDiscoveryClient，按 zqw151/yjx144 查找健康实例，保证 A/网关与 B 服务跨组调用。该改进已由2026-12-16 68/68联调和Nacos截图验证。",
            "第四，统一 Result<T>、BusinessException、GlobalExceptionHandler、Swagger 与自动化联调脚本，提高可维护性和证据可复核性。"
        )
    } else {
        Add-Paragraphs @(
            "第一，预约创建采用远端锁定—本地保存—失败按同一 reservationNo 补偿解锁的链路；审核拒绝、取消和过期扫描在远端失败时回滚本地状态，降低跨服务单边成功风险。",
            "第二，预约状态机严格限制 PENDING_AUDIT→APPROVED→CHECKED_IN→COMPLETED 及 CANCELLED 转换，终态返回409；ReservationExpireTask 使用 Spring @Scheduled 自动扫描超时预约。",
            "第三，评价模块通过状态校验、预约人校验和 uk_reservation_user 唯一约束三层防重复；统计模块通过 Feign 分页聚合并利用 uk_date_venue 实现快照幂等写入。",
            "第四，BUG-3 将统计 PAGE_SIZE 从500调整为100，说明分页上限也是跨服务契约的一部分；修复后统计与快照回归通过。"
        )
    }
    Add-Paragraph "公共创新：A、B 共同保留 gateway-service 的多分组响应式发现与公共68项测试记录；该部分 A 主责实现/验证，B 协助复核，不作为某一人的私有业务模块。"

    Add-Heading "8.2 技术感悟与职业思想" 2 $true
    if ($author -eq "A") {
        Add-Paragraphs @(
            "技术难点：一是场馆并发状态必须在数据库条件更新中保证原子性，并通过50并发测试验证；二是引入 yjx144/yjx151 分组差异后，不能只改 application.yml 注册组，还要让 Gateway 和 Feign 正确查询实例；三是接口路径、权限现状和统计分页上限必须以实际源码为准。",
            "质量意识与团队协作：A（zqw565）负责公共环境与归档，但不能代替 B（yjx144）编写业务实现或执行B独立测试；两份报告共享架构和公共测试，个人模块、数据库和测试分别核对。发现报告与源码不一致时，应以源码、SQL和真实日志纠正，而不是修改测试数字迎合文档。",
            "信息安全与隐私：密码只保存 BCrypt 哈希，VO 不返回密码；数据库凭据通过环境变量注入，不写入源码或报告；不暴露真实密钥。知识产权与诚信：引用 Spring、MyBatis-Plus、Nacos 等官方文档和许可证，不伪造截图、提交记录或个人姓名；未确认事项明确标注待确认，体现职业责任。"
        )
    } else {
        Add-Paragraphs @(
            "技术难点：Feign 超时或异常后的补偿必须保证幂等，预约保存失败用同一预约单号解锁；状态机需覆盖取消、拒绝、完成和过期路径并在远端失败时回滚；统计聚合必须遵守上游分页上限，BUG-3 的 PAGE_SIZE 问题说明了接口契约的重要性。",
            "质量意识与团队协作：B（yjx144）独立执行预约、评价统计10项单元测试与两项JMeter压测，同时复核公共68项结果；共享测试内容在两份报告中保留，但个人模块代码、数据库和测试记录必须对应本人职责。A（zqw565）的既有历史提交与B新增测试证据分开记录，不用共享提交冒充个人独立提交。",
            "信息安全与隐私：评价与用户信息只通过业务ID逻辑关联，不建立跨库外键；密码不进入 VO，接口日志不输出凭据。知识产权与诚信：依赖按官方坐标引用并注明许可证，引用文档标注来源；测试截图保留原日期，不伪造禅道、JMeter或 Git 证据，体现职业责任。"
        )
    }

    Add-Heading "8.3 参考文献及复用资源" 2
    Add-Table @("类别", "名称、作者、出处/链接或版本", "使用位置与用途") @(
        @("参考文献", "Spring Boot 3.2.4 Reference Documentation，https://docs.spring.io/spring-boot/docs/3.2.4/reference/html/", "版本兼容、Web/Validation/Actuator 配置"),
        @("参考文献", "Spring Cloud 2023.0.1、Spring Cloud Alibaba 2023.0.1.0 官方文档", "OpenFeign、Gateway、LoadBalancer、Nacos Discovery"),
        @("技术文档", "MyBatis-Plus 3.5.5 官方文档，https://baomidou.com/", "BaseMapper、LambdaQueryWrapper、分页与条件更新"),
        @("技术文档", "Spring Cloud Gateway 4.1.2、Nacos 2.3.2、Springdoc OpenAPI 2.3.0 官方文档", "lb:// 路由、CORS、分组发现、Swagger UI"),
        @("技术文档", "MySQL 8.0 Reference Manual，https://dev.mysql.com/doc/refman/8.0/；Apache ECharts 文档，https://echarts.apache.org/", "表结构、索引、ON DUPLICATE KEY UPDATE、categories/values"),
        @("复用代码/依赖", "Spring Boot、Spring Cloud、Spring Cloud Alibaba、MyBatis-Plus、Lombok、JUnit 5、Mockito（官方依赖坐标；许可证按项目原记录：Apache 2.0/MIT/EPL 2.0 等）", "框架与测试基础设施；未复制业务源码，未伪造第三方代码")
    ) @(1500, 4800, 2771) 14
}

function Add-TemplateAppendix([string]$author) {
    Add-Heading "附录：提交材料自查清单" 1 $false $true
    Add-Table @("建议提交材料", "核对内容", "自查") @(
        @("个人项目设计报告", "设计、实现、测试、部署及个人贡献齐全", "■（A/B报告已生成；姓名/学号待补充）"),
        @("完整项目源码及配置", "前后端及 Maven 配置、脱敏配置样例（本项目无前端页面）", "■"),
        @("数据库脚本与运行说明", "初始化 SQL、样例数据、启动顺序", "■"),
        @("测试与缺陷记录", "JUnit、Postman/Swagger、JMeter、禅道成果", "■（18 JUnit；68联调；JMeter/禅道为真实历史记录）"),
        @("Git 协作与个人证据", "仓库、分支、提交 ID、任务记录", "■（A=zqw565历史提交；B=yjx144提交2af5b60，分支feature/yjx144-b-tests）")
    ) @(2000, 4300, 2771) 15
    Add-Paragraph "建议提交目录或压缩包命名：学号_姓名_项目名称。具体提交形式和要求以任课教师通知为准。" $false $false
    Add-Paragraph "本人确认本报告独立撰写，个人贡献及运行测试记录真实，引用与复用已如实标注。" $false $false
    if ($author -eq "A") {
        Add-Heading "附录A（扩展） A负责模块与公共测试真实截图" 1 $false $true
        Add-Paragraph "以下截图来自项目真实运行环境：A.1、A.2、A.4 为2026-12-16本次抓取；A.3、A.5、A.6、A.7 保留2026-12-15历史截取日期。证据目录：docs/test-evidence/public-integration-yjx144-20261216、a-runtime-screenshots-20261216、docs/test-evidence/screenshots。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\public-integration-yjx144-20261216\nacos-services-yjx144-20261216.png") "图A-1 Nacos 2.3.2 双分组实测截图" "图类型：中间件运行截图；对应模块：公共Nacos；负责人：A主责/B协作；图说明：2026-12-16 12:48:53，zqw151含user/venue/gateway，yjx144含reservation/feedback，各1个健康实例。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\a-runtime-screenshots-20261216\screenshots\user-service-swagger.png") "图A-2 user-service Swagger UI 真实截图" "图类型：接口页面截图；对应模块：user-service；负责人：A；图说明：2026-12-16 13:11:02，展示用户注册、登录、资料、状态、信用分、分页与内部状态接口。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\screenshots\swagger-venue.png") "图A-3 venue-service Swagger UI 历史真实截图" "图类型：接口页面截图；对应模块：venue-service；负责人：A；图说明：2026-12-15 22:47:38历史截取，展示场馆发布、审核、修改、下架、lock/unlock/finish接口。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\a-runtime-screenshots-20261216\screenshots\gateway-user-status-response.png") "图A-4 Gateway 用户状态接口真实响应" "图类型：接口响应截图；对应模块：Gateway→user-service；负责人：A；图说明：2026-12-16 13:11:03，GET /api/users/1/status 返回 code=200、id=1、status=1、role=STUDENT、creditScore=100。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\screenshots\gateway-venues.png") "图A-5 Gateway 场馆接口历史真实响应" "图类型：接口响应截图；对应模块：Gateway→venue-service；负责人：A；图说明：2026-12-15 22:47:40，GET /api/venues?page=1&size=2 返回 code=200 分页记录。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\screenshots\jmeter-dashboard.png") "图A-6 JMeter 场馆分页历史压测结果" "图类型：性能测试截图；对应模块：venue-service；负责人：A；图说明：2026-12-15，50线程100请求，错误率0%，平均71.52ms，P95 605.90ms，吞吐量20.59请求/s。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\screenshots\zentao-testcases.png") "图A-7 禅道测试用例库历史真实截图" "图类型：测试管理截图；对应项目：公共测试；负责人：A主责/B协作；图说明：2026-12-15 22:16:11，5个模块24条用例，执行结果通过。"
    } else {
        Add-Heading "附录B（扩展） B负责模块与公共测试真实截图" 1 $false $true
        Add-Paragraph "以下截图来自项目真实运行环境：B.1 为2026-12-16 Nacos分组实测；B.2—B.5 为2026-12-16 12:58真实运行截图，补充联调 runId=20261216125654、68/68通过；B.6 为2026-12-15禅道历史截图。证据目录：docs/test-evidence/b-runtime-screenshots-20261216、public-integration-yjx144-20261216、docs/test-evidence/screenshots。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\public-integration-yjx144-20261216\nacos-services-yjx144-20261216.png") "图B-1 Nacos 2.3.2 双分组实测截图" "图类型：中间件运行截图；对应模块：公共Nacos；负责人：A主责/B协作；图说明：2026-12-16 12:48:53，reservation/feedback在yjx144，user/venue/gateway在zqw151，各1个健康实例。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\b-runtime-screenshots-20261216\screenshots\reservation-service-swagger.png") "图B-2 reservation-service Swagger UI 真实截图" "图类型：接口页面截图；对应模块：reservation-service；负责人：B；图说明：2026-12-16 12:58:10，展示预约创建、查询、审核、签到、完成、取消、手动过期扫描、详情接口。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\b-runtime-screenshots-20261216\screenshots\feedback-service-swagger.png") "图B-3 feedback-service Swagger UI 真实截图" "图类型：接口页面截图；对应模块：feedback-service；负责人：B；图说明：2026-12-16 12:58:12，展示统计数据、每日快照和评价管理接口。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\b-runtime-screenshots-20261216\screenshots\gateway-reservation-response.png") "图B-4 Gateway 预约详情真实响应" "图类型：接口响应截图；对应模块：Gateway→reservation-service；负责人：B；图说明：2026-12-16 12:58:13，GET /api/reservations/1 返回 code=200、status=COMPLETED、feeSnapshot=188.50。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\b-runtime-screenshots-20261216\screenshots\gateway-stats-overview-response.png") "图B-5 Gateway 统计概览真实响应" "图类型：接口响应截图；对应模块：Gateway→feedback-service；负责人：B；图说明：2026-12-16 12:58:14，GET /api/stats/overview 返回 code=200、totalReservations=4、totalVenues=6、checkinRate=25.0、avgScore=5.00。"
        Register-Image (Join-Path $ProjectRoot "docs\test-evidence\screenshots\zentao-bug-detail.png") "图B-6 禅道 BUG-3 历史真实截图" "图类型：缺陷管理截图；对应模块：feedback-service；负责人：B主责/A协作；图说明：2026-12-15 22:16:30，BUG-3统计分页500超限、修复为100与回归说明。"
    }
}

function Build-Report([string]$author, [string]$outputPath) {
    $label = if ($author -eq "A") { "制作者 A" } else { "制作者 B" }
    Initialize-Report $author $label
    Add-CommonChapter1 $author
    Add-CommonChapter2 $author
    Add-CommonChapter3 $author
    Add-Chapter4 $author
    Add-Chapter5 $author
    Add-CommonChapter6 $author
    Add-Chapter7 $author
    Add-Chapter8 $author
    Add-TemplateAppendix $author
    [void]$global:Body.AppendChild($global:SectionPr)
    Save-Docx $global:Doc $outputPath $label
    Write-Output "Generated template-aligned report: $outputPath"
}

# Main
$assetsDir = Join-Path $AuditDir "assets"
if (-not (Test-Path -LiteralPath $assetsDir)) { New-Item -ItemType Directory -Path $assetsDir -Force | Out-Null }
Copy-Item -LiteralPath "D:\SpringBoot\实训\report-assets\er.png" -Destination (Join-Path $assetsDir "er.png") -Force

$tmpZip = [System.IO.Compression.ZipFile]::OpenRead($TemplateDocx)
try {
    $entry = $tmpZip.GetEntry("word/document.xml")
    $reader = New-Object System.IO.StreamReader($entry.Open(), [System.Text.Encoding]::UTF8)
    $templateXmlText = $reader.ReadToEnd()
    $reader.Close()
} finally { $tmpZip.Dispose() }
$global:TemplateXmlPath = Join-Path $AuditDir "template-document.xml"
[System.IO.File]::WriteAllText($global:TemplateXmlPath, $templateXmlText, (New-Object System.Text.UTF8Encoding($false)))

Build-Report "A" $OutA
Build-Report "B" $OutB
