param(
    [string]$OutputDir = "D:\SpringBoot\实训\report-assets"
)

Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

function Get-Color([string]$hex) {
    return [System.Drawing.ColorTranslator]::FromHtml($hex)
}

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

function New-Canvas([int]$width, [int]$height, [string]$title, [string]$subtitle = "") {
    $bmp = New-Object System.Drawing.Bitmap -ArgumentList $width, $height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear([System.Drawing.Color]::White)

    $titleFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 30, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
    $subFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 17, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
    $titleBrush = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#17365D")
    $g.DrawString($title, $titleFont, $titleBrush, 40, 20)
    if ($subtitle -ne "") {
        $subBrush = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#5B6573")
        $g.DrawString($subtitle, $subFont, $subBrush, 42, 68)
        $subBrush.Dispose()
    }
    $linePen = New-Object System.Drawing.Pen -ArgumentList (Get-Color "#2F75B5"), 3
    $g.DrawLine($linePen, 40, 104, $width - 40, 104)
    $linePen.Dispose()
    $titleFont.Dispose()
    $subFont.Dispose()
    $titleBrush.Dispose()
    return @{ Bitmap = $bmp; Graphics = $g; Width = $width; Height = $height }
}

function Save-Canvas($canvas, [string]$fileName) {
    $path = Join-Path $OutputDir $fileName
    $canvas.Bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $canvas.Graphics.Dispose()
    $canvas.Bitmap.Dispose()
    Write-Host "Generated $path"
}

function Draw-TextBox(
    $g,
    [string]$text,
    $font,
    [string]$colorHex,
    [float]$x,
    [float]$y,
    [float]$w,
    [float]$h,
    [string]$align = "center",
    [string]$valign = "center"
) {
    $brush = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $colorHex)
    $rect = New-Object System.Drawing.RectangleF -ArgumentList $x, $y, $w, $h
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = if ($align -eq "left") { [System.Drawing.StringAlignment]::Near } else { [System.Drawing.StringAlignment]::Center }
    $fmt.LineAlignment = if ($valign -eq "top") { [System.Drawing.StringAlignment]::Near } else { [System.Drawing.StringAlignment]::Center }
    $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
    $g.DrawString($text, $font, $brush, $rect, $fmt)
    $fmt.Dispose()
    $brush.Dispose()
}

function Draw-Box(
    $g,
    [float]$x,
    [float]$y,
    [float]$w,
    [float]$h,
    [string]$title,
    [string]$body = "",
    [string]$fillHex = "#DEEBF7",
    [string]$borderHex = "#2F75B5",
    [int]$titleSize = 21,
    [int]$bodySize = 16
) {
    $path = New-RoundedRectPath $x $y $w $h 12
    $fill = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $fillHex)
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $borderHex), 2.5
    $g.FillPath($fill, $path)
    $g.DrawPath($pen, $path)
    $fill.Dispose()
    $pen.Dispose()
    $path.Dispose()

    $titleFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", $titleSize, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
    $bodyFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", $bodySize, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
    if ($body -ne "") {
        $titleHeight = [Math]::Min(42, $h * 0.42)
        Draw-TextBox $g $title $titleFont "#17365D" $x $y $w $titleHeight
        Draw-TextBox $g $body $bodyFont "#1F2937" $x ($y + $titleHeight - 2) $w ($h - $titleHeight + 2)
    } else {
        Draw-TextBox $g $title $titleFont "#17365D" $x $y $w $h
    }
    $titleFont.Dispose()
    $bodyFont.Dispose()
}

function Draw-Database(
    $g,
    [float]$x,
    [float]$y,
    [float]$w,
    [float]$h,
    [string]$title,
    [string]$body = ""
) {
    $bodyRect = New-Object System.Drawing.RectangleF -ArgumentList $x, ($y + 18), $w, ($h - 18)
    $fill = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#EAF2F8")
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color "#1F4E79"), 2.5
    $g.FillRectangle($fill, $bodyRect)
    $g.DrawRectangle($pen, $x, $y + 18, $w, $h - 18)
    $ellipse = New-Object System.Drawing.RectangleF -ArgumentList $x, $y, $w, 36
    $topBrush = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#BDD7EE")
    $g.FillEllipse($topBrush, $ellipse)
    $g.DrawEllipse($pen, $ellipse)
    $bottomEllipse = New-Object System.Drawing.RectangleF -ArgumentList $x, ($y + $h - 18), $w, 36
    $g.DrawArc($pen, $bottomEllipse, 0, 180)
    $fill.Dispose()
    $topBrush.Dispose()
    $pen.Dispose()
    $titleFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 18, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
    $bodyFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 15, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
    Draw-TextBox $g $title $titleFont "#17365D" $x ($y + 8) $w 26
    if ($body -ne "") {
        Draw-TextBox $g $body $bodyFont "#1F2937" ($x + 8) ($y + 36) ($w - 16) ($h - 58)
    }
    $titleFont.Dispose()
    $bodyFont.Dispose()
}

function Draw-Arrow(
    $g,
    [float]$x1,
    [float]$y1,
    [float]$x2,
    [float]$y2,
    [string]$label = "",
    [string]$colorHex = "#2F5597",
    [float]$width = 3,
    [bool]$dashed = $false
) {
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $colorHex), $width
    $cap = New-Object System.Drawing.Drawing2D.AdjustableArrowCap -ArgumentList 5, 7, $true
    $pen.CustomEndCap = $cap
    if ($dashed) { $pen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash }
    [void]$g.DrawLine($pen, $x1, $y1, $x2, $y2)
    $cap.Dispose()
    $pen.Dispose()

    if ($label -ne "") {
        $font = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 14, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
        $mx = ($x1 + $x2) / 2
        $my = ($y1 + $y2) / 2
        $size = $g.MeasureString($label, $font)
        $rect = New-Object System.Drawing.RectangleF -ArgumentList ($mx - $size.Width / 2 - 4), ($my - $size.Height / 2 - 2), ($size.Width + 8), ($size.Height + 4)
        $bg = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(235, 255, 255, 255))
        $g.FillRectangle($bg, $rect)
        Draw-TextBox $g $label $font "#344054" $rect.X $rect.Y $rect.Width $rect.Height
        $bg.Dispose()
        $font.Dispose()
    }
}

function Draw-Note(
    $g,
    [string]$text,
    [float]$x,
    [float]$y,
    [float]$w,
    [float]$h,
    [string]$fillHex = "#F8FAFC",
    [string]$borderHex = "#CBD5E1",
    [int]$fontSize = 16
) {
    $path = New-RoundedRectPath $x $y $w $h 8
    $fill = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $fillHex)
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $borderHex), 1.5
    $g.FillPath($fill, $path)
    $g.DrawPath($pen, $path)
    $fill.Dispose()
    $pen.Dispose()
    $path.Dispose()
    $font = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", $fontSize, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
    Draw-TextBox $g $text $font "#344054" ($x + 8) ($y + 4) ($w - 16) ($h - 8) "left" "top"
    $font.Dispose()
}

function Draw-EntityBox(
    $g,
    [float]$x,
    [float]$y,
    [float]$w,
    [float]$h,
    [string]$title,
    [string[]]$fields,
    [string]$headerHex,
    [string]$borderHex = "#475569"
) {
    $path = New-RoundedRectPath $x $y $w $h 10
    $fill = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::White)
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $borderHex), 2
    $g.FillPath($fill, $path)
    $g.DrawPath($pen, $path)
    $fill.Dispose()
    $pen.Dispose()
    $path.Dispose()

    $headerRect = New-Object System.Drawing.RectangleF -ArgumentList $x, $y, $w, 42
    $headerBrush = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $headerHex)
    $g.FillRectangle($headerBrush, $headerRect)
    $headerBrush.Dispose()

    $titleFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 19, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
    Draw-TextBox $g $title $titleFont "#FFFFFF" $x $y $w 42
    $titleFont.Dispose()

    $fieldFont = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 14, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
    $lineHeight = ($h - 52) / [Math]::Max(1, $fields.Count)
    for ($i = 0; $i -lt $fields.Count; $i++) {
        $fy = $y + 44 + $i * $lineHeight
        Draw-TextBox $g $fields[$i] $fieldFont "#1F2937" ($x + 10) $fy ($w - 20) $lineHeight "left"
    }
    $fieldFont.Dispose()
}

# -----------------------------------------------------------------------------
# 1. Architecture diagram
# -----------------------------------------------------------------------------
$c = New-Canvas 1600 1050 "图2-1 校园活动与场馆预约平台微服务总体架构" "Spring Boot 3.2.4 · Spring Cloud 2023.0.1 · Spring Cloud Alibaba 2023.0.1.0"
$g = $c.Graphics
$fLarge = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 22, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$fMedium = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 18, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$fSmall = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 15, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)

Draw-Box $g 450 120 700 68 "客户端 / Postman / Swagger UI（本项目未包含前端页面）" "" "#EDF2F7" "#64748B" 20 15
Draw-Box $g 430 220 740 74 "gateway-service :8080`nSpring Cloud Gateway · CORS · GlobalFilter 日志" "" "#DDEBF7" "#2F75B5" 22 16
Draw-Box $g 1250 120 300 116 "Nacos 2.x :8848`n服务注册与发现`nDEFAULT_GROUP" "" "#E2F0D9" "#548235" 21 16

Draw-Arrow $g 800 188 800 220 "HTTP / JSON"
$g.DrawLine((New-Object System.Drawing.Pen -ArgumentList (Get-Color "#2F5597"), 3), 205, 320, 1195, 320)

$services = @(
    @{ X = 60;  Title = "user-service :8081"; Body = "用户 / 角色 / 信用分`nBCrypt 密码校验" },
    @{ X = 390; Title = "venue-service :8082"; Body = "分类 / 发布 / 审核`n原子 lock·unlock·finish" },
    @{ X = 720; Title = "reservation-service :8083"; Body = "预约状态机 / 补偿`n@Scheduled 过期扫描" },
    @{ X = 1050; Title = "feedback-service :8084"; Body = "评价 / 平均分`nECharts 统计 / 快照" }
)
foreach ($s in $services) {
    $cx = $s.X + 145
    Draw-Arrow $g $cx 320 $cx 350
    Draw-Box $g $s.X 350 290 122 $s.Title $s.Body "#EAF2F8" "#2F75B5" 21 15
}

$dashedPen = New-Object System.Drawing.Pen -ArgumentList (Get-Color "#548235"), 2.5
$dashedPen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
[void]$g.DrawLine($dashedPen, 1340, 420, 1510, 420)
[void]$g.DrawLine($dashedPen, 1510, 420, 1510, 236)
$dashedPen.Dispose()
Draw-TextBox $g "注册 / 发现" $fSmall "#375623" 1342 428 160 26

Draw-Note $g "Feign 调用链：venue → user；reservation → user / venue；feedback → reservation / venue" 80 495 1440 42 "#F4F7FB" "#BDD7EE" 16

Draw-Arrow $g 1195 560 880 560 "查询预约 / 场馆统计" "#C55A11"
Draw-Arrow $g 865 590 545 590 "GET / lock / unlock / finish" "#C55A11"
Draw-Arrow $g 535 620 215 620 "用户状态 / 信用分校验" "#C55A11"
Draw-Arrow $g 865 650 215 650 "预约人状态 / 信用分校验" "#C55A11"

Draw-Database $g 70 745 270 112 "MySQL 独立库" "campus_user`nsys_user"
Draw-Database $g 400 745 270 112 "MySQL 独立库" "campus_venue`nvenue_category / venue"
Draw-Database $g 730 745 270 112 "MySQL 独立库" "campus_reservation`nreservation"
Draw-Database $g 1060 745 270 112 "MySQL 独立库" "campus_feedback`nfeedback / stat_snapshot"

$dbPen = New-Object System.Drawing.Pen -ArgumentList (Get-Color "#7F8C8D"), 2.2
$dbPen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
[void]$g.DrawLine($dbPen, 205, 472, 205, 745)
[void]$g.DrawLine($dbPen, 535, 472, 535, 745)
[void]$g.DrawLine($dbPen, 865, 472, 865, 745)
[void]$g.DrawLine($dbPen, 1195, 472, 1195, 745)
$dbPen.Dispose()

Draw-Note $g "设计约束：每个业务服务独享一个 MySQL 逻辑库，不建立跨库外键；跨服务仅保存业务 ID，并通过 Feign 校验与补偿保证一致性。" 80 900 1440 58 "#F0F7EE" "#A9D08E" 17
Draw-TextBox $g "依据项目实际 pom.xml、application.yml 与 Feign 客户端绘制" $fSmall "#667085" 40 995 1520 28
$fLarge.Dispose(); $fMedium.Dispose(); $fSmall.Dispose()
Save-Canvas $c "architecture.png"

# -----------------------------------------------------------------------------
# 2. E-R / logical relation diagram
# -----------------------------------------------------------------------------
$c = New-Canvas 1600 1050 "图3-1 数据库 E-R 与跨服务逻辑关联图" "4 个独立逻辑库 · 不使用跨库外键 · 仅通过业务 ID 逻辑关联"
$g = $c.Graphics

Draw-EntityBox $g 45 140 330 245 "sys_user（campus_user）" @(
    "PK  id : BIGINT",
    "UK  username : VARCHAR(50)",
    "UK  student_no : VARCHAR(30)",
    "     password : VARCHAR(255) BCrypt",
    "     role / credit_score / status",
    "IDX role, status"
) "#2F75B5"

Draw-EntityBox $g 45 665 330 165 "venue_category（campus_venue）" @(
    "PK  id : BIGINT",
    "UK  name : VARCHAR(50)",
    "     description : VARCHAR(200)",
    "     status : TINYINT"
) "#548235"

Draw-EntityBox $g 460 130 370 300 "venue（campus_venue）" @(
    "PK  id : BIGINT",
    "     publisher_id : BIGINT → sys_user.id",
    "     category_id : BIGINT → venue_category.id",
    "     name / venue_type / location",
    "     capacity / fee / start_time / end_time",
    "     status / locked_reservation_no",
    "IDX publisher, status, category, start_time"
) "#548235"

Draw-EntityBox $g 985 140 360 270 "reservation（campus_reservation）" @(
    "PK  id : BIGINT",
    "UK  reservation_no : VARCHAR(64)",
    "     user_id : BIGINT → sys_user.id",
    "     venue_id : BIGINT → venue.id",
    "     venue_name / fee_snapshot",
    "     start_time / end_time / participants",
    "     status : 预约状态机",
    "IDX user, venue, status, reservation_no"
) "#C55A11"

Draw-EntityBox $g 985 650 360 235 "feedback（campus_feedback）" @(
    "PK  id : BIGINT",
    "     reservation_id : BIGINT → reservation.id",
    "     user_id : BIGINT → sys_user.id",
    "     venue_id : BIGINT → venue.id",
    "     score : TINYINT (1~5)",
    "     content : VARCHAR(500)",
    "UK (reservation_id, user_id)"
) "#7030A0"

Draw-EntityBox $g 460 675 370 205 "stat_snapshot（campus_feedback）" @(
    "PK  id : BIGINT",
    "UK  (stat_date, venue_id)",
    "     reservation_count : INT",
    "     checkin_count : INT",
    "     avg_score : DECIMAL(5,2)",
    "     create_time : DATETIME"
) "#7030A0"

Draw-Box $g 600 480 430 82 "跨服务业务 ID 逻辑关联" "无数据库外键；由各服务校验与补偿保证一致性" "#FFF2CC" "#BF9000" 19 15

Draw-Arrow $g 740 480 290 385 "user_id" "#7F6000" 2.2 $true
Draw-Arrow $g 800 480 640 430 "venue_id" "#7F6000" 2.2 $true
Draw-Arrow $g 910 480 1070 410 "reservation_id" "#7F6000" 2.2 $true
Draw-Arrow $g 920 562 1080 650 "reservation_id / venue_id" "#7F6000" 2.2 $true
Draw-Arrow $g 690 562 640 675 "venue_id" "#7F6000" 2.2 $true
Draw-Arrow $g 375 700 645 432 "category_id" "#548235" 2.2 $true

Draw-Note $g "说明：user_id、publisher_id、venue_id、reservation_id 均为逻辑业务 ID；任何服务不直连其他服务数据库，统计服务通过 Feign 聚合预约与场馆数据。" 60 930 1480 60 "#F4F7FB" "#BDD7EE" 16
Save-Canvas $c "er.png"

# -----------------------------------------------------------------------------
# 3. Reservation flow diagram
# -----------------------------------------------------------------------------
$c = New-Canvas 1600 1120 "图4-1 核心业务流程：创建预约、原子锁定与补偿" "对应 ReservationServiceImpl.create() 与 VenueMapper 条件更新 SQL"
$g = $c.Graphics

$mainX = 140
$mainW = 760
$steps = @(
    @{ Y = 130; H = 62; Title = "1. 接收 POST /api/reservations（userId、venueId、起止时间、participants）"; Fill = "#EDF2F7"; Border = "#64748B" },
    @{ Y = 220; H = 68; Title = "2. Feign 查询用户：用户存在、status=1、creditScore >= 60"; Fill = "#DEEBF7"; Border = "#2F75B5" },
    @{ Y = 316; H = 68; Title = "3. Feign 查询场馆：存在、status=AVAILABLE、publisherId != userId"; Fill = "#DEEBF7"; Border = "#2F75B5" },
    @{ Y = 412; H = 66; Title = "4. 校验 startTime < endTime、participants >= 1 且不超过容量"; Fill = "#DEEBF7"; Border = "#2F75B5" },
    @{ Y = 506; H = 58; Title = "5. 生成唯一预约单号 reservationNo"; Fill = "#E2F0D9"; Border = "#548235" },
    @{ Y = 592; H = 72; Title = "6. Feign PUT /api/venues/{id}/lock?reservationNo=...`n条件 SQL：UPDATE ... WHERE status='AVAILABLE'"; Fill = "#FFF2CC"; Border = "#BF9000" },
    @{ Y = 692; H = 66; Title = "7. 锁定结果确认：返回 true；false 则 409；超时先 GET 查询"; Fill = "#FCE4D6"; Border = "#C55A11" },
    @{ Y = 786; H = 72; Title = "8. 保存 reservation：status=PENDING_AUDIT`nfeeSnapshot / venueName 取场馆服务返回值"; Fill = "#E2F0D9"; Border = "#548235" },
    @{ Y = 888; H = 66; Title = "9. 返回 Result<ReservationVO>；场馆 LOCKED，预约 PENDING_AUDIT"; Fill = "#DDEBF7"; Border = "#2F75B5" }
)
foreach ($s in $steps) {
    Draw-Box $g $mainX $s.Y $mainW $s.H $s.Title "" $s.Fill $s.Border 17 15
}
for ($i = 0; $i -lt $steps.Count - 1; $i++) {
    $y1 = $steps[$i].Y + $steps[$i].H
    $y2 = $steps[$i + 1].Y
    Draw-Arrow $g ($mainX + $mainW / 2) $y1 ($mainX + $mainW / 2) $y2 "" "#2F5597"
}

$branchX = 1010
$branchW = 500
Draw-Box $g $branchX 220 $branchW 78 "业务校验失败" "缺少用户/禁用/信用分不足/场馆非可用/自预约/时间非法`n统一抛出 BusinessException，返回明确 code 与 message" "#FCE4D6" "#C00000" 19 15
Draw-Box $g $branchX 336 $branchW 90 "锁定结果不确定（Feign 超时）" "先查询场馆详情：`n• LOCKED 且单号匹配 → 确认为本预约锁定`n• 否则调用 unlock(id, reservationNo) 安全补偿" "#FFF2CC" "#BF9000" 19 15
Draw-Box $g $branchX 470 $branchW 84 "锁定返回 false" "场馆已被其他预约锁定或状态改变`n返回 409 业务错误，不重复锁定" "#FCE4D6" "#C55A11" 19 15
Draw-Box $g $branchX 610 $branchW 100 "本地保存 reservation 失败" "立即调用 unlock(venueId, reservationNo)`n解锁 SQL 要求 status='LOCKED' 且单号匹配`n只释放本预约单号，避免误解锁其他预约" "#FCE4D6" "#C00000" 19 15
Draw-Box $g $branchX 770 $branchW 110 "后续状态与场馆联动" "审核拒绝 / 取消 / 过期扫描 → unlock → AVAILABLE`n审核通过 → APPROVED`n签到 → CHECKED_IN；完成 → finish → FINISHED" "#E2F0D9" "#548235" 19 15

Draw-Arrow $g 900 254 1010 254 "失败" "#C00000"
Draw-Arrow $g 900 380 1010 380 "异常分支" "#BF9000"
Draw-Arrow $g 900 625 1010 625 "保存异常" "#C00000"
Draw-Arrow $g 900 684 1010 378 "确认锁定或补偿" "#BF9000" 2.2 $true
Draw-Arrow $g 900 822 1010 822 "状态机" "#548235" 2.2 $true

Draw-Note $g "关键并发控制：VenueMapper.lockVenue() 使用单条 UPDATE 条件语句，InnoDB 行锁保证同一 AVAILABLE 场馆最多只有一个请求更新成功（影响行数=1）。" 100 990 1400 54 "#F0F7EE" "#A9D08E" 17
Save-Canvas $c "reservation_flow.png"

# -----------------------------------------------------------------------------
# 4. Sequence diagram
# -----------------------------------------------------------------------------
$c = New-Canvas 1600 1120 "图4-2 创建预约核心时序图" "客户端 → 网关 → 预约服务 → 用户/场馆服务 → MySQL"
$g = $c.Graphics

$actors = @(
    @{ X = 55;  W = 160; Title = "客户端 / Postman"; Color = "#64748B"; Fill = "#EDF2F7" },
    @{ X = 285; W = 160; Title = "gateway-service"; Color = "#2F75B5"; Fill = "#DDEBF7" },
    @{ X = 515; W = 180; Title = "reservation-service"; Color = "#C55A11"; Fill = "#FCE4D6" },
    @{ X = 765; W = 160; Title = "user-service"; Color = "#548235"; Fill = "#E2F0D9" },
    @{ X = 995; W = 170; Title = "venue-service"; Color = "#BF9000"; Fill = "#FFF2CC" },
    @{ X = 1240; W = 220; Title = "campus_reservation DB"; Color = "#7030A0"; Fill = "#EADCF4" }
)
foreach ($a in $actors) {
    Draw-Box $g $a.X 130 $a.W 66 $a.Title "" $a.Fill $a.Color 18 14
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color "#94A3B8"), 2
    $pen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
    [void]$g.DrawLine($pen, ($a.X + $a.W / 2), 198, ($a.X + $a.W / 2), 930)
    $pen.Dispose()
}

$fMsg = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 14, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
function Draw-Message([float]$x1, [float]$y1, [float]$x2, [float]$y2, [string]$label, [bool]$dashed = $false, [string]$colorHex = "#2F5597") {
    Draw-Arrow $g $x1 $y1 $x2 $y2 "" $colorHex 2.6 $dashed
    $midX = ($x1 + $x2) / 2
    $labelY = $y1 - 30
    $size = $g.MeasureString($label, $fMsg)
    $rect = New-Object System.Drawing.RectangleF -ArgumentList ($midX - $size.Width / 2 - 6), $labelY, ($size.Width + 12), 26
    $bg = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(240, 255, 255, 255))
    $g.FillRectangle($bg, $rect)
    $bg.Dispose()
    Draw-TextBox $g $label $fMsg "#344054" $rect.X $rect.Y $rect.Width $rect.Height
}

Draw-Message 135 245 365 245 "POST /api/reservations"
Draw-Message 365 290 605 290 "lb://reservation-service"
Draw-Message 605 345 845 345 "Feign GET /users/{id}/status"
Draw-Message 845 388 605 388 "status / role / creditScore"
Draw-Message 605 445 1080 445 "Feign GET /venues/{id}"
Draw-Message 1080 488 605 488 "fee / status / publisherId"

Draw-Box $g 500 506 340 54 "本地业务校验：信用分、自预约、时间、人数；生成 reservationNo" "" "#FFF2CC" "#BF9000" 17 14
Draw-Message 605 600 1080 600 "Feign PUT lock(venueId, reservationNo)"
Draw-Message 1080 642 1350 642 "条件 UPDATE ... WHERE status='AVAILABLE'"
Draw-Message 1350 688 1080 688 "affected rows = 1 / 0"
Draw-Message 1080 728 605 728 "Result<Boolean>"
Draw-Message 605 775 1350 775 "INSERT reservation (PENDING_AUDIT, feeSnapshot)"
Draw-Message 1350 815 605 815 "主键 id"
Draw-Message 605 858 365 858 "Result<ReservationVO>"
Draw-Message 365 895 215 895 "HTTP 200 + 统一 Result JSON"

Draw-Note $g "异常路径：Feign 超时或结果不确定时，先 GET 场馆核实 locked_reservation_no；确认属于本单则继续，否则调用 unlock(id, reservationNo) 条件补偿。本地 INSERT 失败同样执行该解锁。最终结果用 BusinessException 与 Result<T> 统一返回。" 90 955 1420 80 "#FCE4D6" "#F4B183" 16
$fMsg.Dispose()
Save-Canvas $c "sequence.png"

# -----------------------------------------------------------------------------
# 5. Test summary image
# -----------------------------------------------------------------------------
$c = New-Canvas 1600 1000 "图4-3 关键功能测试与运行验证摘要" "依据本次实际执行的 mvn test、68项端到端联调与 JMeter 压测结果绘制，不冒充 IDE 截图"
$g = $c.Graphics
$fKpi = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 42, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$fKpiLabel = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 18, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
$fPanelTitle = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 23, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$fPanelBody = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 18, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)

$kpis = @(
    @{ X = 70;  Value = "18";    Label = "JUnit 全部通过"; Color = "#2F75B5"; Fill = "#DDEBF7" },
    @{ X = 450; Value = "68/68"; Label = "端到端检查"; Color = "#548235"; Fill = "#E2F0D9" },
    @{ X = 830; Value = "100";   Label = "JMeter 请求数"; Color = "#BF9000"; Fill = "#FFF2CC" },
    @{ X = 1210; Value = "0%";   Label = "压测错误率"; Color = "#7030A0"; Fill = "#EADCF4" }
)
foreach ($k in $kpis) {
    Draw-Box $g $k.X 135 320 130 "" "" $k.Fill $k.Color 20 15
    Draw-TextBox $g $k.Value $fKpi $k.Color ($k.X + 10) 145 300 68
    Draw-TextBox $g $k.Label $fKpiLabel "#344054" ($k.X + 10) 212 300 34
}

Draw-Box $g 70 305 720 520 "" "" "#FFFFFF" "#CBD5E1" 18 15
Draw-TextBox $g "各模块测试数量" $fPanelTitle "#17365D" 100 325 660 44
$bars = @(
    @{ Label = "user-service"; Value = 4 },
    @{ Label = "venue-service"; Value = 4 },
    @{ Label = "reservation-service"; Value = 7 },
    @{ Label = "feedback-service"; Value = 3 }
)
$barY = 395
$maxWidth = 360
foreach ($b in $bars) {
    Draw-TextBox $g $b.Label $fPanelBody "#344054" 100 $barY 210 35 "left"
    $w = ($b.Value / 7.0) * $maxWidth
    $rect = New-Object System.Drawing.RectangleF -ArgumentList 320, ($barY + 6), $w, 24
    $brush = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#2F75B5")
    $g.FillRectangle($brush, $rect)
    $brush.Dispose()
    Draw-TextBox $g "$($b.Value)" $fPanelBody "#17365D" (330 + $w) $barY 60 35 "left"
    $barY += 68
}
Draw-Note $g "测试映射：TC01~TC15 全部覆盖，并额外验证保存失败补偿解锁。`n测试代码与数量（共18）：`n• user-service/.../UserServiceTest.java（4）`n• venue-service/.../VenueServiceTest.java（4）`n• reservation-service/.../ReservationServiceTest.java（7）`n• feedback-service/.../FeedbackServiceTest.java（2）`n• feedback-service/.../StatsServiceTest.java（1）" 100 645 660 165 "#F8FAFC" "#CBD5E1" 14

Draw-Box $g 830 305 700 520 "" "" "#FFFFFF" "#CBD5E1" 18 15
Draw-TextBox $g "关键验证结果" $fPanelTitle "#17365D" 860 325 640 44
$checks = @(
    "✓ JUnit 5：18项全部通过，0失败",
    "✓ mvn package：6工程SUCCESS / 5个JAR",
    "✓ 端到端联调：68项检查全部通过",
    "✓ Nacos：5个服务健康实例注册",
    "✓ 预约闭环：发布→预约→签到→完成→评价→统计",
    "✓ 异常/权限：禁用、审核拒绝、终态保护、取消解锁",
    "✓ 生命周期：分类、场馆修改/下架/删除",
    "✓ 定时任务：@Scheduled自动取消过期预约",
    "✓ 并发锁：50并发仅1个成功并安全解锁",
    "✓ Gateway：6条lb://路由 / CORS 200 / health UP",
    "✓ JMeter：100请求/0错误/20.59 req/s",
    "✓ 响应：平均71.52ms，P95 605.90ms"
)
$cy = 376
foreach ($item in $checks) {
    Draw-TextBox $g $item $fPanelBody "#1F2937" 870 $cy 620 42 "left"
    $cy += 39
}

Draw-Note $g "可核验材料：README.md、sql/campus_venue_init.sql、各模块 src/test、*/target/surefire-reports、runtime-logs/integration-results.json、jmeter-summary.json 与 jmeter-report/index.html。" 80 875 1440 65 "#F0F7EE" "#A9D08E" 17
$fKpi.Dispose(); $fKpiLabel.Dispose(); $fPanelTitle.Dispose(); $fPanelBody.Dispose()
Save-Canvas $c "test_summary.png"

# -----------------------------------------------------------------------------
# 6. Deployment verification topology
# -----------------------------------------------------------------------------
$c = New-Canvas 1600 1000 "图6-1 系统部署与运行验证拓扑" "MySQL 8.0.34 + Nacos 2.3.2 + 5个微服务全链路联调与 JMeter 压测"
$g = $c.Graphics

Draw-Box $g 110 140 310 105 "Nacos 2.x · 127.0.0.1:8848" "服务注册与发现`nDEFAULT_GROUP" "#E2F0D9" "#548235" 20 15
Draw-Box $g 1180 140 310 105 "MySQL 8.0 · 127.0.0.1:3306" "4 个独立逻辑库`n账号密码由环境变量注入" "#EAF2F8" "#1F4E79" 20 15
Draw-Box $g 475 140 650 90 "gateway-service :8080" "Spring Cloud Gateway · lb:// 路由 · CORS · GlobalFilter" "#DDEBF7" "#2F75B5" 22 16

$svc = @(
    @{ X = 50;  Title = "user-service :8081"; Body = "campus_user`nSwagger / OpenAPI"; Fill = "#EAF2F8"; Border = "#2F75B5" },
    @{ X = 400; Title = "venue-service :8082"; Body = "campus_venue`nlock / unlock / finish"; Fill = "#F0F7EE"; Border = "#548235" },
    @{ X = 750; Title = "reservation-service :8083"; Body = "campus_reservation`n@Scheduled 过期扫描"; Fill = "#FDF2E9"; Border = "#C55A11" },
    @{ X = 1100; Title = "feedback-service :8084"; Body = "campus_feedback`nECharts JSON / 快照"; Fill = "#F4ECF8"; Border = "#7030A0" }
)
foreach ($s in $svc) {
    Draw-Box $g $s.X 350 350 125 $s.Title $s.Body $s.Fill $s.Border 20 15
}
Draw-Arrow $g 800 230 800 350 "路由转发"
Draw-Arrow $g 225 350 265 245 "注册" "#548235" 2.2 $true
Draw-Note $g "端口约定：gateway 8080；user 8081；venue 8082；reservation 8083；feedback 8084。Nacos 默认 127.0.0.1:8848，数据库默认 127.0.0.1:3306。" 90 525 1420 55 "#F4F7FB" "#BDD7EE" 17

Draw-TextBox $g "已完成的真实联调与压测验证" (New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 23, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)) "#17365D" 90 600 1420 46 "left"
$cards = @(
    @{ X = 80;  Value = "5 / 5"; Label = "Nacos 健康`n服务实例"; Fill = "#DDEBF7"; Border = "#2F75B5" },
    @{ X = 450; Value = "68/68"; Label = "端到端联调`n检查通过"; Fill = "#E2F0D9"; Border = "#548235" },
    @{ X = 820; Value = "100"; Label = "JMeter`n请求总数"; Fill = "#FFF2CC"; Border = "#BF9000" },
    @{ X = 1190; Value = "0%"; Label = "压测错误率`n20.59 req/s"; Fill = "#EADCF4"; Border = "#7030A0" }
)
foreach ($card in $cards) {
    Draw-Box $g $card.X 670 330 125 $card.Value $card.Label $card.Fill $card.Border 28 16
}
Draw-Note $g "实际结果：MySQL 8.0.34、Nacos 2.3.2、JDK 17 环境下完成真实全链路联调；JMeter 50线程/5秒Ramp-Up/2次循环，平均 71.52ms、P95 605.90ms、错误率 0%。证据位于 runtime-logs。" 90 840 1420 76 "#F0F7EE" "#A9D08E" 16
Save-Canvas $c "deployment_verify.png"

# -----------------------------------------------------------------------------
# 7. Issue tracking / regression record
# -----------------------------------------------------------------------------
$c = New-Canvas 1600 1000 "图5-1 问题排查与回归记录" "本地排查记录（当前环境未部署禅道，本图不冒充禅道截图）"
$g = $c.Graphics
$issues = @(
    @{
        No = "DEV-01"; Title = "IntelliJ 未识别 Maven 子模块";
        Phenomenon = "Java 文件显示橙色咖啡杯，src/main/java 非蓝色源码根，包名不折叠";
        Cause = ".idea 缺少 modules.xml 与子模块 .iml；外部构建缓存仍只有初始根模块";
        Fix = "补齐 modules.xml、5 个 .iml、JDK17/Lombok/UTF-8 配置，关闭外部模块存储";
        Result = "模块注册与源码根校验通过；重开并 Maven Reload 后正常识别"
    },
    @{
        No = "DEV-02"; Title = "统计服务 Feign 分页尺寸超过上限";
        Phenomenon = "端到端联调 /api/stats/overview 返回503：预约服务统计聚合失败";
        Cause = "StatsServiceImpl.PAGE_SIZE=500，而预约/场馆分页接口最大页大小为100";
        Fix = "PAGE_SIZE改为100，同步更新 StatsServiceTest 并重新打包";
        Result = "68/68集成检查通过；概览、趋势、分布、快照接口全部通过"
    },
    @{
        No = "DEV-03"; Title = "Gateway 路由排障信息不可见";
        Phenomenon = "actuator 暴露列表含 gateway，但 /actuator/gateway/routes 返回 404";
        Cause = "Spring Cloud Gateway 4.1.2 的 management.endpoint.gateway.enabled 默认 false";
        Fix = "在 gateway application.yml 显式启用 gateway actuator endpoint";
        Result = "重启后核验 6 条 lb:// 路由；CORS 预检 200；GlobalFilter 日志正常"
    }
)

$y = 135
foreach ($issue in $issues) {
    Draw-Box $g 60 $y 1480 235 "" "" "#FFFFFF" "#CBD5E1" 18 15
    Draw-Box $g 85 ($y + 20) 180 48 $issue.No "" "#DDEBF7" "#2F75B5" 22 15
    Draw-TextBox $g $issue.Title (New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 22, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)) "#17365D" 290 ($y + 20) 1180 50 "left"
    Draw-TextBox $g "现象：$($issue.Phenomenon)" (New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 16, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)) "#344054" 95 ($y + 78) 1400 35 "left"
    Draw-TextBox $g "原因：$($issue.Cause)" (New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 16, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)) "#344054" 95 ($y + 116) 1400 35 "left"
    Draw-TextBox $g "修复：$($issue.Fix)" (New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 16, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)) "#344054" 95 ($y + 154) 1400 35 "left"
    Draw-TextBox $g "回归：$($issue.Result)" (New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 16, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)) "#375623" 95 ($y + 191) 1400 32 "left"
    $y += 260
}
Draw-Note $g "说明：上述记录来自项目生成、单元测试、68项端到端联调与JMeter压测过程中的真实问题；未虚构禅道缺陷编号或截图。" 70 925 1460 48 "#FFF2CC" "#BF9000" 17
Save-Canvas $c "defect_tracking.png"

Write-Host "All report images generated in $OutputDir"
