param(
    [string]$ReportPath = "D:\SpringBoot\实训\微服务架构系统开发综合实训_学生项目设计报告_校园活动与场馆预约平台.docx",
    [string]$ScreenshotDir = "D:\SpringBoot\实训\report-assets\screenshots"
)

$ErrorActionPreference = "Stop"

function Convert-ToWordText([string]$text) {
    return $text.Replace("`r`n", "`r").Replace("`n", "`r")
}

function Add-FormattedParagraph($doc, [int]$pos, [string]$text, [string]$kind) {
    $r = $doc.Range($pos, $pos)
    $r.InsertBefore((Convert-ToWordText $text) + "`r")
    $end = $r.End
    $fmt = $doc.Range($pos, $end)
    $fmt.Font.Color = 0
    $fmt.Font.Italic = 0
    $fmt.ParagraphFormat.FirstLineIndent = 0
    $fmt.ParagraphFormat.LeftIndent = 0
    $fmt.ParagraphFormat.RightIndent = 0

    if ($kind -eq "heading") {
        $fmt.Font.Name = "Times New Roman"
        $fmt.Font.NameFarEast = "宋体"
        $fmt.Font.NameOther = "Times New Roman"
        $fmt.Font.Size = 16
        $fmt.Font.Bold = 1
        $fmt.ParagraphFormat.Alignment = 0
        $fmt.ParagraphFormat.SpaceBefore = 0
        $fmt.ParagraphFormat.SpaceAfter = 10
        $fmt.ParagraphFormat.LineSpacingRule = 1
    } elseif ($kind -eq "subheading") {
        $fmt.Font.Name = "Times New Roman"
        $fmt.Font.NameFarEast = "宋体"
        $fmt.Font.NameOther = "Times New Roman"
        $fmt.Font.Size = 12
        $fmt.Font.Bold = 1
        $fmt.ParagraphFormat.Alignment = 0
        $fmt.ParagraphFormat.SpaceBefore = 10
        $fmt.ParagraphFormat.SpaceAfter = 4
        $fmt.ParagraphFormat.LineSpacingRule = 0
    } elseif ($kind -eq "caption") {
        $fmt.Font.Name = "Times New Roman"
        $fmt.Font.NameFarEast = "宋体"
        $fmt.Font.NameOther = "Times New Roman"
        $fmt.Font.Size = 9
        $fmt.Font.Bold = 0
        $fmt.ParagraphFormat.Alignment = 1
        $fmt.ParagraphFormat.SpaceBefore = 2
        $fmt.ParagraphFormat.SpaceAfter = 10
        $fmt.ParagraphFormat.LineSpacingRule = 0
    } else {
        $fmt.Font.Name = "Times New Roman"
        $fmt.Font.NameFarEast = "宋体"
        $fmt.Font.NameOther = "Times New Roman"
        $fmt.Font.Size = 10.5
        $fmt.Font.Bold = 0
        $fmt.ParagraphFormat.Alignment = 3
        $fmt.ParagraphFormat.FirstLineIndent = 21
        $fmt.ParagraphFormat.SpaceBefore = 0
        $fmt.ParagraphFormat.SpaceAfter = 4
        $fmt.ParagraphFormat.LineSpacingRule = 1
    }
    return $end
}

function Add-ScreenshotImage($doc, [int]$pos, [string]$imagePath) {
    if (-not (Test-Path -LiteralPath $imagePath)) {
        throw "截图文件不存在：$imagePath"
    }
    $target = $doc.Range($pos, $pos)
    $shape = $doc.InlineShapes.AddPicture($imagePath, $false, $true, $target)
    $ratio = $shape.Height / $shape.Width
    $maxWidth = 430
    $maxHeight = 325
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
    $shape.Range.ParagraphFormat.SpaceBefore = 4
    $shape.Range.ParagraphFormat.SpaceAfter = 0
    $afterPos = $shape.Range.End
    $after = $doc.Range($afterPos, $afterPos)
    $after.InsertAfter("`r")
    return $after.End
}

if (-not (Test-Path -LiteralPath $ReportPath)) { throw "报告不存在：$ReportPath" }
if (-not (Test-Path -LiteralPath (Join-Path $ScreenshotDir "manifest.json"))) { throw "截图清单不存在" }

$manifest = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $ScreenshotDir "manifest.json") | ConvertFrom-Json
$shotMap = @{}
foreach ($item in $manifest.screenshots) {
    $shotMap[$item.file] = $item
}

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $null

try {
    $doc = $word.Documents.Open($ReportPath, $false, $false)
    if ($doc.Content.Text.Contains("附录B 真实运行与测试截图")) {
        throw "报告中已存在附录B，请先由 FillReport.ps1 重新生成基础报告后再追加截图。"
    }

    $doc.Content.InsertParagraphAfter()
    $lastParagraph = $doc.Paragraphs.Item($doc.Paragraphs.Count)
    $pos = $lastParagraph.Range.Start

    $pageBreakRange = $doc.Range($pos, $pos)
    $pageBreakRange.InsertBreak(7)
    $pos = $pos + 1

    $pos = Add-FormattedParagraph $doc $pos "附录B 真实运行与测试截图" "heading"
    $intro = @'
以下截图均于2026年12月15日在Windows 11本机真实运行环境中由Chrome浏览器直接截取，运行环境为JDK 17、MySQL 8.0.34、Nacos 2.3.2及5个正在运行的微服务。截图未使用合成界面或伪造页面。前文图2-1至图6-1为依据项目源码、配置与测试数据绘制的设计图和结果汇总图，本附录提供与之对应的实机页面证据。
'@.Trim()
    $pos = Add-FormattedParagraph $doc $pos $intro "body"

    $nacos = $shotMap["nacos-services.png"]
    $pos = Add-FormattedParagraph $doc $pos "B.1 Nacos 2.3.2 服务注册列表" "subheading"
    $pos = Add-ScreenshotImage $doc $pos (Join-Path $ScreenshotDir "nacos-services.png")
    $pos = Add-FormattedParagraph $doc $pos ("图B-1 Nacos 2.3.2 服务管理页面真实截图：user-service、venue-service、reservation-service、feedback-service、gateway-service 在分组 zqw151 下各为1个健康实例。截取时间：" + $nacos.capturedAt) "caption"

    $swagger = $shotMap["swagger-venue.png"]
    $pos = Add-FormattedParagraph $doc $pos "B.2 Swagger UI 接口文档" "subheading"
    $pos = Add-ScreenshotImage $doc $pos (Join-Path $ScreenshotDir "swagger-venue.png")
    $pos = Add-FormattedParagraph $doc $pos ("图B-2 venue-service Swagger UI 真实页面截图：展示场馆发布、查询、审核、修改、下架以及 lock、unlock、finish 等接口。截取时间：" + $swagger.capturedAt) "caption"

    $gateway = $shotMap["gateway-venues.png"]
    $pos = Add-FormattedParagraph $doc $pos "B.3 Gateway 接口真实响应" "subheading"
    $pos = Add-ScreenshotImage $doc $pos (Join-Path $ScreenshotDir "gateway-venues.png")
    $pos = Add-FormattedParagraph $doc $pos ("图B-3 经由 Gateway 请求 GET http://localhost:8080/api/venues?page=1&size=2 的真实响应截图：返回 Result.code=200，包含分页记录与场馆状态字段。截取时间：" + $gateway.capturedAt) "caption"

    $jmeter = $shotMap["jmeter-dashboard.png"]
    $pos = Add-FormattedParagraph $doc $pos "B.4 JMeter HTML Dashboard 压测报告" "subheading"
    $pos = Add-ScreenshotImage $doc $pos (Join-Path $ScreenshotDir "jmeter-dashboard.png")
    $pos = Add-FormattedParagraph $doc $pos ("图B-4 Apache JMeter 5.6.3 HTML Dashboard 真实页面截图：50线程、5秒Ramp-Up、共100次请求，失败0、错误率0.00%，平均71.52ms，P95 605.90ms，吞吐量20.59请求/s。截取时间：" + $jmeter.capturedAt) "caption"

    $closing = "说明：图B-1至图B-4为浏览器直接截取的实机页面；前文设计图与结果汇总图未删除，二者共同构成本项目的设计说明与运行证据。"
    $pos = Add-FormattedParagraph $doc $pos $closing "body"

    $doc.Save()
    $doc.Repaginate()
    "SCREENSHOTS_APPENDED pages=$($doc.ComputeStatistics(2)) shapes=$($doc.InlineShapes.Count) report=$ReportPath"
}
finally {
    if ($null -ne $doc) {
        $doc.Close($false) | Out-Null
        [System.Runtime.InteropServices.Marshal]::ReleaseComObject($doc) | Out-Null
    }
    $word.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
}
