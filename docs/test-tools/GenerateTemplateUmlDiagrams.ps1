param(
    [string]$OutputDir = "D:\SpringBoot\实训\campus-venue-parent\docs\report-audit-20261216\diagrams"
)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

function Get-Color([string]$hex) {
    return [System.Drawing.ColorTranslator]::FromHtml($hex)
}

function New-RoundedPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    [void]$path.AddArc($x, $y, $d, $d, 180, 90)
    [void]$path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    [void]$path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    [void]$path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Draw-TextBlock(
    $g,
    [string]$text,
    [string]$fontName,
    [int]$fontSize,
    [bool]$bold,
    [string]$colorHex,
    [float]$x,
    [float]$y,
    [float]$w,
    [float]$h,
    [string]$align = "center",
    [string]$valign = "center"
) {
    $style = if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
    $font = New-Object System.Drawing.Font -ArgumentList $fontName, $fontSize, $style, ([System.Drawing.GraphicsUnit]::Pixel)
    $brush = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $colorHex)
    $rect = New-Object System.Drawing.RectangleF -ArgumentList $x, $y, $w, $h
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = if ($align -eq "left") { [System.Drawing.StringAlignment]::Near } else { [System.Drawing.StringAlignment]::Center }
    $fmt.LineAlignment = if ($valign -eq "top") { [System.Drawing.StringAlignment]::Near } else { [System.Drawing.StringAlignment]::Center }
    $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
    $g.DrawString($text, $font, $brush, $rect, $fmt)
    $fmt.Dispose()
    $brush.Dispose()
    $font.Dispose()
}

function New-Diagram([int]$width, [int]$height, [string]$title, [string]$subtitle) {
    $bmp = New-Object System.Drawing.Bitmap -ArgumentList $width, $height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear([System.Drawing.Color]::White)
    Draw-TextBlock $g $title "Microsoft YaHei" 29 $true "#17365D" 40 18 ($width - 80) 42 "left" "center"
    Draw-TextBlock $g $subtitle "Microsoft YaHei" 16 $false "#5B6573" 42 61 ($width - 84) 28 "left" "center"
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color "#2F75B5"), 3
    $g.DrawLine($pen, 40, 102, $width - 40, 102)
    $pen.Dispose()
    return @{ Bitmap = $bmp; Graphics = $g; Width = $width; Height = $height }
}

function Save-Diagram($canvas, [string]$fileName) {
    $path = Join-Path $OutputDir $fileName
    $canvas.Bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $canvas.Graphics.Dispose()
    $canvas.Bitmap.Dispose()
    Write-Output "Generated $path"
}

function Draw-Box($g, [float]$x, [float]$y, [float]$w, [float]$h, [string]$title, [string]$body = "", [string]$kind = "normal") {
    $fillHex = "#EAF2F8"; $borderHex = "#2F75B5"; $titleColor = "#17365D"
    if ($kind -eq "start") { $fillHex = "#E8F5E9"; $borderHex = "#548235" }
    if ($kind -eq "error") { $fillHex = "#FCE8E6"; $borderHex = "#C0392B"; $titleColor = "#9C0006" }
    if ($kind -eq "external") { $fillHex = "#FFF4E5"; $borderHex = "#C55A11"; $titleColor = "#9C4A00" }
    if ($kind -eq "state") { $fillHex = "#F4ECF7"; $borderHex = "#7D3C98"; $titleColor = "#5B2C6F" }
    $path = New-RoundedPath $x $y $w $h 10
    $fill = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $fillHex)
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $borderHex), 2.2
    $g.FillPath($fill, $path)
    $g.DrawPath($pen, $path)
    $fill.Dispose(); $pen.Dispose(); $path.Dispose()
    if ($body -ne "") {
        $titleH = [Math]::Min(33, $h * 0.45)
        Draw-TextBlock $g $title "Microsoft YaHei" 18 $true $titleColor $x ($y + 2) $w $titleH
        Draw-TextBlock $g $body "Microsoft YaHei" 14 $false "#1F2937" ($x + 6) ($y + $titleH - 1) ($w - 12) ($h - $titleH + 1)
    } else {
        Draw-TextBlock $g $title "Microsoft YaHei" 18 $true $titleColor $x ($y + 2) $w ($h - 4)
    }
}

function Draw-Diamond($g, [float]$cx, [float]$cy, [float]$w, [float]$h, [string]$text) {
    $points = @(
        (New-Object System.Drawing.PointF -ArgumentList $cx, ($cy - $h / 2)),
        (New-Object System.Drawing.PointF -ArgumentList ($cx + $w / 2), $cy),
        (New-Object System.Drawing.PointF -ArgumentList $cx, ($cy + $h / 2)),
        (New-Object System.Drawing.PointF -ArgumentList ($cx - $w / 2), $cy)
    )
    $fill = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#FFF2CC")
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color "#BF9000"), 2.2
    $g.FillPolygon($fill, $points)
    $g.DrawPolygon($pen, $points)
    $fill.Dispose(); $pen.Dispose()
    Draw-TextBlock $g $text "Microsoft YaHei" 15 $true "#7F6000" ($cx - $w / 2 + 16) ($cy - $h / 2 + 12) ($w - 32) ($h - 24)
}

function Draw-Arrow($g, [float]$x1, [float]$y1, [float]$x2, [float]$y2, [string]$label = "", [string]$colorHex = "#2F5597", [bool]$dashed = $false) {
    $color = Get-Color $colorHex
    $pen = New-Object System.Drawing.Pen -ArgumentList $color, 2.2
    if ($dashed) { $pen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash }
    $g.DrawLine($pen, $x1, $y1, $x2, $y2)
    $pen.Dispose()
    $angle = [Math]::Atan2(($y2 - $y1), ($x2 - $x1))
    $size = 10
    $p1 = New-Object System.Drawing.PointF -ArgumentList $x2, $y2
    $p2 = New-Object System.Drawing.PointF -ArgumentList ($x2 - $size * [Math]::Cos($angle - 0.45)), ($y2 - $size * [Math]::Sin($angle - 0.45))
    $p3 = New-Object System.Drawing.PointF -ArgumentList ($x2 - $size * [Math]::Cos($angle + 0.45)), ($y2 - $size * [Math]::Sin($angle + 0.45))
    $brush = New-Object System.Drawing.SolidBrush -ArgumentList $color
    $g.FillPolygon($brush, @($p1, $p2, $p3))
    $brush.Dispose()
    if ($label -ne "") {
        $font = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 13, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
        $textSize = $g.MeasureString($label, $font)
        $mx = ($x1 + $x2) / 2
        $my = ($y1 + $y2) / 2
        $rect = New-Object System.Drawing.RectangleF -ArgumentList ($mx - $textSize.Width / 2 - 3), ($my - $textSize.Height - 2), ($textSize.Width + 6), ($textSize.Height + 2)
        $bg = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(242, 255, 255, 255))
        $g.FillRectangle($bg, $rect)
        $tb = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#344054")
        $g.DrawString($label, $font, $tb, $rect.X, $rect.Y)
        $tb.Dispose(); $bg.Dispose(); $font.Dispose()
    }
}

function Draw-PolyArrow($g, $points, [string]$label = "", [string]$colorHex = "#2F5597", [bool]$dashed = $false) {
    $color = Get-Color $colorHex
    $pen = New-Object System.Drawing.Pen -ArgumentList $color, 2.2
    if ($dashed) { $pen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash }
    for ($i = 0; $i -lt $points.Count - 1; $i++) {
        $g.DrawLine($pen, $points[$i].X, $points[$i].Y, $points[$i + 1].X, $points[$i + 1].Y)
    }
    $pen.Dispose()
    $a = $points[$points.Count - 2]
    $b = $points[$points.Count - 1]
    Draw-Arrow $g $a.X $a.Y $b.X $b.Y "" $colorHex $dashed
    if ($label -ne "") {
        $font = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 13, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
        $size = $g.MeasureString($label, $font)
        $mid = $points[[int]([Math]::Floor(($points.Count - 1) / 2))]
        $bg = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(242, 255, 255, 255))
        $g.FillRectangle($bg, $mid.X - 2, $mid.Y - 22, $size.Width + 4, $size.Height + 2)
        $tb = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#344054")
        $g.DrawString($label, $font, $tb, $mid.X, $mid.Y - 23)
        $tb.Dispose(); $bg.Dispose(); $font.Dispose()
    }
}

function Draw-Note($g, [float]$x, [float]$y, [float]$w, [float]$h, [string]$text, [string]$fillHex = "#F4F7FB", [string]$borderHex = "#BDD7EE") {
    $path = New-RoundedPath $x $y $w $h 8
    $fill = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $fillHex)
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $borderHex), 1.6
    $g.FillPath($fill, $path)
    $g.DrawPath($pen, $path)
    $fill.Dispose(); $pen.Dispose(); $path.Dispose()
    Draw-TextBlock $g $text "Microsoft YaHei" 14 $false "#344054" ($x + 10) ($y + 4) ($w - 20) ($h - 8) "left" "center"
}

function Draw-SequenceBase($g, $lifelines, [float]$topY = 118, [float]$bottomY = 1000) {
    $positions = @()
    foreach ($line in $lifelines) {
        $x = [float]$line.X
        $positions += $x
        $fillHex = "#EAF2F8"; $borderHex = "#2F75B5"; $titleColor = "#17365D"
        if ($line.Kind -eq "external") { $fillHex = "#FFF4E5"; $borderHex = "#C55A11"; $titleColor = "#9C4A00" }
        $boxPath = New-RoundedPath ($x - 94) $topY 188 58 10
        $boxFill = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $fillHex)
        $boxPen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $borderHex), 2.2
        $g.FillPath($boxFill, $boxPath)
        $g.DrawPath($boxPen, $boxPath)
        $boxFill.Dispose(); $boxPen.Dispose(); $boxPath.Dispose()
        Draw-TextBlock $g $line.Title "Microsoft YaHei" 15 $true $titleColor ($x - 90) ($topY + 2) 180 54
        $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color "#667085"), 1.6
        $pen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
        $g.DrawLine($pen, $x, ($topY + 58), $x, $bottomY)
        $pen.Dispose()
    }
    return $positions
}

function Draw-SeqMessage($g, $xs, [int]$from, [int]$to, [float]$y, [string]$label, [string]$style = "sync", [string]$colorHex = "#2F5597") {
    $x1 = [float]$xs[$from]; $x2 = [float]$xs[$to]
    $dashed = ($style -eq "return")
    if ($from -eq $to) {
        $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $colorHex), 2
        if ($dashed) { $pen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash }
        $g.DrawLine($pen, $x1, $y, ($x1 + 56), $y)
        $g.DrawLine($pen, ($x1 + 56), $y, ($x1 + 56), ($y + 26))
        $g.DrawLine($pen, ($x1 + 56), ($y + 26), ($x1 + 3), ($y + 26))
        $pen.Dispose()
        Draw-Arrow $g ($x1 + 56) ($y + 26) $x1 ($y + 26) "" $colorHex $dashed
        Draw-TextBlock $g $label "Microsoft YaHei" 13 $false "#344054" ($x1 + 66) ($y - 2) 300 42 "left" "top"
        return
    }
    $direction = if ($x2 -gt $x1) { 1 } else { -1 }
    Draw-Arrow $g $x1 $y ($x2 - 4 * $direction) $y "" $colorHex $dashed
    $font = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 13, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
    $size = $g.MeasureString($label, $font)
    $mid = ($x1 + $x2) / 2
    $bg = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(242, 255, 255, 255))
    $g.FillRectangle($bg, ($mid - $size.Width / 2 - 2), ($y - $size.Height - 1), ($size.Width + 4), ($size.Height + 1))
    $tb = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#344054")
    $g.DrawString($label, $font, $tb, ($mid - $size.Width / 2), ($y - $size.Height))
    $tb.Dispose(); $bg.Dispose(); $font.Dispose()
}

function Draw-SeqFrame($g, [float]$x, [float]$y, [float]$w, [float]$h, [string]$label, [string]$colorHex = "#7F8C8D") {
    $pen = New-Object System.Drawing.Pen -ArgumentList (Get-Color $colorHex), 1.6
    $pen.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
    $g.DrawRectangle($pen, $x, $y, $w, $h)
    $pen.Dispose()
    $font = New-Object System.Drawing.Font -ArgumentList "Microsoft YaHei", 13, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
    $brush = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color $colorHex)
    $size = $g.MeasureString($label, $font)
    $bg = New-Object System.Drawing.SolidBrush -ArgumentList (Get-Color "#F8FAFC")
    $g.FillRectangle($bg, $x, $y, $size.Width + 14, $size.Height + 4)
    $g.DrawString($label, $font, $brush, $x + 6, $y + 1)
    $bg.Dispose(); $brush.Dispose(); $font.Dispose()
}

# -----------------------------------------------------------------------------
# 1. user-service
# -----------------------------------------------------------------------------
$c = New-Diagram 1600 1080 "user-service 核心业务流程图" "主责：A ｜ 协作：B ｜ 覆盖注册、登录、状态转换、信用分与 Feign 入站校验"
$g = $c.Graphics
Draw-Box $g 40 130 330 64 "Gateway / 客户端" "POST /register、/login；用户查询" "external"
Draw-Box $g 1190 130 370 64 "venue / reservation Feign" "GET /api/users/{id}/status" "external"
Draw-Box $g 40 235 170 72 "接收注册请求" "" "start"
Draw-Diamond $g 350 271 230 92 "用户名/学号已存在？"
Draw-Box $g 530 240 180 62 "抛 409 异常" "不执行 INSERT" "error"
Draw-Box $g 760 235 230 72 "BCrypt 加密" "credit_score=100；status=1"
Draw-Box $g 1040 235 210 72 "INSERT sys_user" "唯一约束兜底"
Draw-Box $g 1290 235 260 72 "返回脱敏 UserVO" "不含 password"
Draw-Arrow $g 210 271 235 271 ""
Draw-Arrow $g 465 271 530 271 "是"
Draw-Arrow $g 350 317 350 352 "否（重复）" "#C0392B"
Draw-Box $g 240 352 220 50 "BusinessException(409)" "" "error"
Draw-Arrow $g 695 271 760 271 ""
Draw-Arrow $g 990 271 1040 271 ""
Draw-Arrow $g 1250 271 1290 271 ""

Draw-Box $g 40 445 170 72 "接收登录请求" "" "start"
Draw-Box $g 260 445 210 72 "按 username 查询" "SysUserMapper"
Draw-Diamond $g 620 481 250 92 "密码正确且 status=1？"
Draw-Box $g 820 445 230 72 "返回 UserVO" "保留角色/信用分"
Draw-Box $g 500 560 280 58 "401 密码错误 / 403 账号被禁用" "" "error"
Draw-Arrow $g 210 481 260 481 ""
Draw-Arrow $g 470 481 495 481 ""
Draw-Arrow $g 745 481 820 481 "是"
Draw-Arrow $g 620 527 620 560 "否" "#C0392B"

Draw-Box $g 40 680 330 86 "Feign 入站：状态查询" "venue/reservation → GET /{id}/status" "external"
Draw-Box $g 430 680 300 86 "UserServiceImpl.getStatus" "返回 id/status/role/creditScore"
Draw-Box $g 790 680 330 86 "信用分扣减" "UPDATE GREATEST(credit_score-points,0)"
Draw-Box $g 1180 680 370 86 "状态转换：1 启用 ↔ 0 禁用" "PUT /{id}/status；status=0 后登录/发布/预约返回403" "state"
Draw-Arrow $g 370 723 430 723 "跨服务"
Draw-Arrow $g 730 723 790 723 ""
Draw-Arrow $g 1120 723 1180 723 ""

Draw-Note $g 40 815 1510 84 "条件分支与异常路径：注册唯一性冲突返回409；密码错误返回401；禁用账号返回403；信用分最低为0。`n跨服务调用：venue-service 在发布/修改/审核时、reservation-service 在创建预约时通过 Feign 调用本服务状态接口。" "#F4F7FB" "#BDD7EE"
Draw-TextBlock $g "图类型：核心业务流程图 ｜ 对应模块：user-service ｜ 图说明依据：UserController/UserServiceImpl/SysUserMapper" "Microsoft YaHei" 14 $false "#667085" 40 930 1500 28 "left" "center"
Save-Diagram $c "user-flow.png"

$c = New-Diagram 1600 1080 "user-service 核心业务 UML 设计图" "UML 时序图 ｜ 主责：A ｜ 协作：B ｜ 展示注册、登录、状态查询与异常返回"
$g = $c.Graphics
$xs = Draw-SequenceBase $g @(
    @{ X = 120; Title = "Client / Gateway"; Kind = "external" },
    @{ X = 370; Title = "UserController"; Kind = "normal" },
    @{ X = 650; Title = "UserServiceImpl"; Kind = "normal" },
    @{ X = 925; Title = "SysUserMapper"; Kind = "normal" },
    @{ X = 1180; Title = "MySQL"; Kind = "normal" },
    @{ X = 1435; Title = "UserVO / StatusVO"; Kind = "normal" }
) 120 1010
Draw-SeqMessage $g $xs 0 1 220 "POST /register 或 /login"
Draw-SeqMessage $g $xs 1 2 266 "register(dto) / login(dto)"
Draw-SeqMessage $g $xs 2 3 312 "countByUsername / countByStudentNo / selectOne"
Draw-SeqMessage $g $xs 3 4 358 "SELECT sys_user"
Draw-SeqMessage $g $xs 4 3 404 "查询结果"
Draw-SeqMessage $g $xs 3 2 450 "用户 / 统计值" "return"
Draw-SeqFrame $g 235 480 900 118 "alt 条件分支"
Draw-SeqMessage $g $xs 2 1 526 "重复注册：throw BusinessException(409)" "return" "#C0392B"
Draw-SeqMessage $g $xs 2 1 566 "登录失败：401 密码错误 / 403 禁用" "return" "#C0392B"
Draw-SeqFrame $g 235 610 1240 170 "else 校验通过"
Draw-SeqMessage $g $xs 2 2 646 "BCrypt 编码；creditScore=100；status=1"
Draw-SeqMessage $g $xs 2 3 686 "insert(user) / updateStatus(id,status)"
Draw-SeqMessage $g $xs 3 4 722 "INSERT / UPDATE sys_user"
Draw-SeqMessage $g $xs 2 5 758 "组装脱敏 UserVO" "return"
Draw-SeqMessage $g $xs 2 1 826 "UserVO / InternalUserStatusVO" "return"
Draw-SeqMessage $g $xs 1 0 870 "Result<T>（code=200/401/403/409）" "return"
Draw-Note $g 40 930 1510 86 "状态转换：status=1 启用 ↔ status=0 禁用；credit_score 原子扣减且不低于0。`n跨服务调用：venue-service / reservation-service -> Feign GET /api/users/{id}/status -> UserController.getStatus -> UserServiceImpl.getStatus -> SysUserMapper -> InternalUserStatusVO。" "#F4F7FB" "#BDD7EE"
Save-Diagram $c "user-sequence.png"

# -----------------------------------------------------------------------------
# 2. venue-service
# -----------------------------------------------------------------------------
$c = New-Diagram 1600 1140 "venue-service 核心业务流程图" "主责：A ｜ 协作：B ｜ 覆盖发布审核、状态转换、条件锁定/解锁/结束与并发异常"
$g = $c.Graphics
Draw-Box $g 40 140 220 70 "发布场馆" "POST /api/venues" "start"
Draw-Box $g 300 140 240 70 "Feign：user-service" "查询发布者状态" "external"
Draw-Diamond $g 675 175 230 88 "发布者已启用？"
Draw-Box $g 585 258 180 56 "403 禁用异常" "" "error"
Draw-Box $g 850 140 280 70 "参数与分类校验" "capacity≥1；fee≥0；start<end" "normal"
Draw-Box $g 1180 140 240 70 "400 参数异常" "不保存场馆" "error"
Draw-Box $g 850 268 280 64 "初始状态 PENDING_AUDIT" "保存 venue；等待管理员审核" "state"
Draw-Arrow $g 260 175 300 175 ""
Draw-Arrow $g 540 175 560 175 ""
Draw-Arrow $g 790 175 850 175 "是"
Draw-Arrow $g 675 219 675 258 "否" "#C0392B"
Draw-Arrow $g 1130 175 1180 175 "不合法" "#C0392B"
Draw-Arrow $g 990 210 990 268 "通过"

Draw-Box $g 40 395 230 70 "管理员审核" "PUT /{id}/audit?pass=" "start"
Draw-Diamond $g 470 430 240 90 "管理员且待审核？"
Draw-Box $g 390 525 220 56 "403 越权 / 409 非法状态" "" "error"
Draw-Diamond $g 900 430 220 90 "pass = true？"
Draw-Box $g 1130 385 370 70 "状态 AVAILABLE" "管理员审核通过；可被锁定" "state"
Draw-Box $g 1130 485 370 70 "状态 OFFLINE" "管理员审核拒绝" "state"
Draw-Arrow $g 270 430 350 430 ""
Draw-Arrow $g 470 475 470 525 "否" "#C0392B"
Draw-Arrow $g 590 430 790 430 "是"
Draw-Arrow $g 1010 430 1130 420 "是"
Draw-PolyArrow $g @(
    (New-Object System.Drawing.PointF -ArgumentList 900,475),
    (New-Object System.Drawing.PointF -ArgumentList 900,520),
    (New-Object System.Drawing.PointF -ArgumentList 1130,520)
) "否"
Draw-PolyArrow $g @(
    (New-Object System.Drawing.PointF -ArgumentList 850,322),
    (New-Object System.Drawing.PointF -ArgumentList 100,322),
    (New-Object System.Drawing.PointF -ArgumentList 100,395)
) "待审核记录" "#548235" $true

Draw-Box $g 40 610 300 80 "reservation-service Feign" "PUT /{id}/lock?reservationNo=xxx" "external"
Draw-Diamond $g 520 650 260 90 "单条 UPDATE 影响行数=1？"
Draw-Box $g 720 610 330 80 "LOCKED + locked_reservation_no" "WHERE status='AVAILABLE'" "state"
Draw-Box $g 390 735 300 58 "返回 false / 业务冲突 409" "50并发仅1个请求成功" "error"
Draw-Box $g 1100 585 450 90 "后续状态转换" "unlock：LOCKED+单号匹配→AVAILABLE并清空单号`nfinish：LOCKED+单号匹配→FINISHED" "state"
Draw-Box $g 1100 700 450 86 "下架/删除状态规则" "offline：仅 AVAILABLE→OFFLINE`nDELETE：LOCKED拒绝；AVAILABLE/FINISHED→OFFLINE；PENDING/OFFLINE删除" "normal"
Draw-Arrow $g 340 650 390 650 ""
Draw-Arrow $g 650 650 720 650 "是"
Draw-Arrow $g 520 695 520 735 "否（0行）" "#C0392B"
Draw-Arrow $g 1050 650 1100 630 "后续"

Draw-Note $g 40 855 1510 106 "条件与异常：Feign 查询发布者禁用返回403；参数非法返回400；非管理员审核返回403；非 PENDING_AUDIT 审核返回409；`nlock/unlock/finish 均使用带状态与预约单号条件的单条 UPDATE，影响行数为0时返回 false，避免超订与误解锁。`n跨服务调用：venue-service → user-service（状态/角色）；reservation-service → venue-service（lock/unlock/finish）。" "#F4F7FB" "#BDD7EE"
Draw-TextBlock $g "图类型：核心业务流程图 ｜ 对应模块：venue-service ｜ 图说明依据：VenueController/CategoryController/VenueServiceImpl/VenueMapper" "Microsoft YaHei" 14 $false "#667085" 40 980 1500 28 "left" "center"
Save-Diagram $c "venue-flow.png"

$c = New-Diagram 1600 1080 "venue-service 核心业务 UML 设计图" "UML 时序图 ｜ 主责：A ｜ 协作：B ｜ 展示锁定/解锁/结束的并发条件与跨服务调用"
$g = $c.Graphics
$xs = Draw-SequenceBase $g @(
    @{ X = 120; Title = "reservation-service"; Kind = "external" },
    @{ X = 390; Title = "VenueController"; Kind = "normal" },
    @{ X = 665; Title = "VenueServiceImpl"; Kind = "normal" },
    @{ X = 930; Title = "VenueMapper"; Kind = "normal" },
    @{ X = 1180; Title = "MySQL"; Kind = "normal" },
    @{ X = 1440; Title = "user-service Feign"; Kind = "external" }
) 120 1010
Draw-SeqMessage $g $xs 0 1 215 "PUT /api/venues/{id}/lock?reservationNo=xxx"
Draw-SeqMessage $g $xs 1 2 260 "lockVenue(id, reservationNo)"
Draw-SeqMessage $g $xs 2 3 305 "UPDATE venue SET status='LOCKED' WHERE status='AVAILABLE'"
Draw-SeqMessage $g $xs 3 4 350 "执行条件 UPDATE"
Draw-SeqMessage $g $xs 4 3 396 "affectedRows" "return"
Draw-SeqMessage $g $xs 3 2 442 "affectedRows" "return"
Draw-SeqFrame $g 210 475 1320 120 "alt 条件分支与并发异常"
Draw-SeqMessage $g $xs 2 0 520 "affectedRows=1：Result.success(true)" "return" "#2E7D32"
Draw-SeqMessage $g $xs 2 0 562 "affectedRows=0：返回 false / 409 场馆不可预约" "return" "#C0392B"
Draw-SeqMessage $g $xs 0 1 640 "PUT unlock 或 finish（同一 reservationNo）"
Draw-SeqMessage $g $xs 1 2 682 "unlockVenue / finishVenue"
Draw-SeqMessage $g $xs 2 3 724 "UPDATE ... WHERE status='LOCKED' AND locked_reservation_no=?"
Draw-SeqMessage $g $xs 3 4 766 "条件 UPDATE"
Draw-SeqMessage $g $xs 2 0 810 "单号匹配：AVAILABLE 或 FINISHED；否则 false" "return"
Draw-SeqMessage $g $xs 2 5 855 "发布/审核权限校验：Feign GET /api/users/{id}/status"
Draw-SeqMessage $g $xs 5 2 897 "status=0 返回403；ADMIN 才能审核" "return" "#C55A11"
Draw-Note $g 40 930 1510 86 "状态转换：PENDING_AUDIT→AVAILABLE/OFFLINE；AVAILABLE→LOCKED；LOCKED→FINISHED/AVAILABLE；AVAILABLE→OFFLINE。`n异常路径：条件更新影响行数为0时返回 false；越权返回403；非法状态返回409；补偿请求必须使用相同预约单号。" "#F4F7FB" "#BDD7EE"
Save-Diagram $c "venue-sequence.png"

# -----------------------------------------------------------------------------
# 3. reservation-service
# -----------------------------------------------------------------------------
$c = New-Diagram 1600 1240 "reservation-service 核心业务流程图" "主责：B ｜ 协作：A ｜ 覆盖预约状态机、补偿、终态保护和定时过期扫描"
$g = $c.Graphics
Draw-Box $g 40 130 220 70 "创建预约" "POST /api/reservations" "start"
Draw-Box $g 300 130 250 70 "Feign：user-service" "校验启用与信用分" "external"
Draw-Diamond $g 720 165 240 90 "信用≥60且启用？"
Draw-Box $g 260 255 230 56 "403 禁用 / 信用不足" "" "error"
Draw-Arrow $g 260 165 300 165 ""
Draw-Arrow $g 550 165 600 165 ""
Draw-PolyArrow $g @(
    (New-Object System.Drawing.PointF -ArgumentList 720,210),
    (New-Object System.Drawing.PointF -ArgumentList 720,235),
    (New-Object System.Drawing.PointF -ArgumentList 375,235),
    (New-Object System.Drawing.PointF -ArgumentList 375,255)
) "否" "#C0392B"

Draw-Box $g 930 130 300 70 "Feign：venue-service" "getVenue；自预约校验" "external"
Draw-Box $g 1270 130 270 70 "Feign：lock" "原子锁定场馆" "external"
Draw-Arrow $g 840 165 930 165 "是"
Draw-Arrow $g 1230 165 1270 165 ""

Draw-Diamond $g 690 365 360 96 "非自己发布且 lock 成功？"
Draw-Box $g 470 435 280 56 "400 自预约 / 409 场馆不可预约" "" "error"
Draw-Box $g 900 330 270 70 "PENDING_AUDIT" "保存 feeSnapshot" "state"
Draw-Diamond $g 1330 365 230 90 "INSERT 成功？"
Draw-Box $g 1160 475 310 64 "调用 unlock(同一单号)补偿" "返回业务错误" "error"
Draw-Box $g 1490 330 70 70 "成功" "" "start"
Draw-PolyArrow $g @(
    (New-Object System.Drawing.PointF -ArgumentList 1405,200),
    (New-Object System.Drawing.PointF -ArgumentList 1405,255),
    (New-Object System.Drawing.PointF -ArgumentList 690,255),
    (New-Object System.Drawing.PointF -ArgumentList 690,317)
) "getVenue + lock 返回"
Draw-Arrow $g 870 365 900 365 "是"
Draw-Arrow $g 1170 365 1215 365 "INSERT"
Draw-Arrow $g 1445 365 1490 365 "是"
Draw-Arrow $g 1330 410 1330 475 "否（异常）" "#C0392B"
Draw-Arrow $g 690 413 690 435 "否（400/409）" "#C0392B"

Draw-Box $g 70 590 250 70 "PENDING_AUDIT" "待审核" "state"
Draw-Box $g 420 590 250 70 "APPROVED" "管理员审核通过" "state"
Draw-Box $g 770 590 250 70 "CHECKED_IN" "预约人签到" "state"
Draw-Box $g 1110 590 250 70 "COMPLETED" "终态；完成场馆" "state"
Draw-Box $g 480 740 260 70 "CANCELLED" "终态；释放场馆" "state"
Draw-Arrow $g 320 625 420 625 "审核通过"
Draw-Arrow $g 670 625 770 625 "签到"
Draw-Arrow $g 1020 625 1110 625 "完成"
Draw-PolyArrow $g @(
    (New-Object System.Drawing.PointF -ArgumentList 195,660),
    (New-Object System.Drawing.PointF -ArgumentList 195,775),
    (New-Object System.Drawing.PointF -ArgumentList 480,775)
) "审核拒绝/用户取消/过期"
Draw-PolyArrow $g @(
    (New-Object System.Drawing.PointF -ArgumentList 545,660),
    (New-Object System.Drawing.PointF -ArgumentList 545,740)
) "用户取消/过期"
Draw-Note $g 800 720 720 88 "完成：先本地 COMPLETED → Feign venue finish；远端失败回滚本地状态。`n取消/拒绝/过期：本地 CANCELLED → Feign unlock；解锁失败回滚本地状态。`nCOMPLETED/CANCELLED 为终态，再次变更返回409。" "#FFF4E5" "#F4B183"

Draw-Box $g 80 880 360 76 "ReservationExpireTask" "@Scheduled 启动后30秒，每60秒扫描" "start"
Draw-Box $g 500 880 380 76 "条件查询最多200条" "PENDING_AUDIT 超30分钟`nAPPROVED 超30分钟" "normal"
Draw-Box $g 950 880 280 76 "状态转 CANCELLED" "调用 venue unlock" "state"
Draw-Box $g 1280 880 260 76 "解锁失败回滚" "记录日志；终态不可逆" "error"
Draw-Arrow $g 440 918 500 918 ""
Draw-Arrow $g 880 918 950 918 ""
Draw-Arrow $g 1230 918 1280 918 "异常"

Draw-Note $g 40 1015 1510 100 "条件分支与异常路径：用户禁用/信用分不足403；自预约400；场馆 lock 失败409；本地保存失败使用同一 reservationNo 补偿 unlock；`n终态 COMPLETED/CANCELLED 再次审核/签到/完成/取消均返回409；所有跨服务失败均执行回滚或补偿。" "#F4F7FB" "#BDD7EE"
Draw-TextBlock $g "图类型：核心业务流程图 ｜ 对应模块：reservation-service ｜ 图说明依据：ReservationController/ReservationServiceImpl/ReservationExpireTask/Feign 客户端" "Microsoft YaHei" 14 $false "#667085" 40 1135 1500 28 "left" "center"
Save-Diagram $c "reservation-flow.png"

$c = New-Diagram 1600 1120 "reservation-service 核心业务 UML 设计图" "UML 时序图 ｜ 主责：B ｜ 协作：A ｜ 展示 Feign 跨服务调用、条件锁定、补偿与回滚"
$g = $c.Graphics
$xs = Draw-SequenceBase $g @(
    @{ X = 110; Title = "Gateway / Client"; Kind = "external" },
    @{ X = 335; Title = "Reservation`nController"; Kind = "normal" },
    @{ X = 585; Title = "Reservation`nServiceImpl"; Kind = "normal" },
    @{ X = 830; Title = "UserClient"; Kind = "external" },
    @{ X = 1070; Title = "VenueClient"; Kind = "external" },
    @{ X = 1300; Title = "Reservation`nMapper"; Kind = "normal" },
    @{ X = 1480; Title = "MySQL"; Kind = "normal" }
) 120 1040
Draw-SeqMessage $g $xs 0 1 205 "POST /api/reservations（userId, venueId, time, participants）"
Draw-SeqMessage $g $xs 1 2 248 "create(dto)"
Draw-SeqMessage $g $xs 2 3 291 "getStatus(userId)"
Draw-SeqMessage $g $xs 3 2 334 "status / creditScore" "return"
Draw-SeqMessage $g $xs 2 4 380 "getVenue(venueId)"
Draw-SeqMessage $g $xs 4 2 423 "VenueDTO(publisherId, fee)" "return"
Draw-SeqFrame $g 190 455 1350 110 "alt 校验失败"
Draw-SeqMessage $g $xs 2 1 500 "禁用/信用不足403；自预约400" "return" "#C0392B"
Draw-SeqMessage $g $xs 2 4 560 "lockVenue(venueId, reservationNo)"
Draw-SeqMessage $g $xs 4 2 603 "true / false" "return"
Draw-SeqFrame $g 190 630 1350 155 "alt 锁定或保存异常 / 补偿"
Draw-SeqMessage $g $xs 2 1 675 "lock=false：throw BusinessException(409)" "return" "#C0392B"
Draw-SeqMessage $g $xs 2 5 720 "insert(reservation, feeSnapshot, PENDING_AUDIT)"
Draw-SeqMessage $g $xs 5 6 754 "INSERT reservation"
Draw-SeqMessage $g $xs 2 4 795 "INSERT异常：unlock(venueId, 同一 reservationNo)" "return" "#C0392B"
Draw-SeqMessage $g $xs 2 1 850 "成功：Result<PENDING_AUDIT>；异常：业务错误" "return"
Draw-SeqMessage $g $xs 1 0 890 "Result<ReservationVO>" "return"
Draw-Note $g 40 940 1510 100 "状态转换：PENDING_AUDIT→APPROVED→CHECKED_IN→COMPLETED；PENDING_AUDIT/APPROVED→CANCELLED。`n条件与异常：lock 失败409；insert 失败用同一预约单号补偿 unlock；complete 调 finish 失败回滚 COMPLETED；cancel/拒绝/过期调 unlock 失败回滚 CANCELLED。" "#F4F7FB" "#BDD7EE"
Save-Diagram $c "reservation-sequence.png"

# -----------------------------------------------------------------------------
# 4. feedback-service
# -----------------------------------------------------------------------------
$c = New-Diagram 1600 1160 "feedback-service 核心业务流程图" "主责：B ｜ 协作：A ｜ 覆盖评价校验、重复拦截、统计聚合、BUG-3 与快照幂等写入"
$g = $c.Graphics
Draw-Box $g 40 130 210 70 "提交评价" "POST /api/feedback" "start"
Draw-Box $g 300 130 300 70 "Feign：reservation-service" "查询预约详情" "external"
Draw-Diamond $g 805 165 260 90 "status=COMPLETED？"
Draw-Box $g 1010 130 230 70 "409 未完成预约" "拒绝评价" "error"
Draw-Arrow $g 250 165 300 165 ""
Draw-Arrow $g 600 165 675 165 ""
Draw-Arrow $g 935 165 1010 165 "否" "#C0392B"

Draw-Diamond $g 805 295 260 90 "userId 与预约人匹配？"
Draw-Box $g 1010 260 230 70 "403 越权评价" "预约人不匹配" "error"
Draw-Arrow $g 805 210 805 250 "是"
Draw-Arrow $g 935 295 1010 295 "否" "#C0392B"

Draw-Diamond $g 800 425 300 94 "score 1~5 且未重复？"
Draw-Box $g 1110 390 280 70 "400 分值非法 / 409 重复评价" "唯一约束 uk_reservation_user" "error"
Draw-Box $g 380 390 250 70 "INSERT feedback" "venueId 取预约详情" "normal"
Draw-Box $g 70 390 240 70 "返回 FeedbackVO" "" "start"
Draw-Arrow $g 800 340 800 378 "是"
Draw-Arrow $g 950 425 1110 425 "否" "#C0392B"
Draw-Arrow $g 650 425 630 425 "是"
Draw-Arrow $g 380 425 310 425 ""

Draw-Box $g 40 585 370 76 "统计接口（ECharts JSON）" "/overview、/reservation-trend、/venue-usage、/score-distribution" "start"
Draw-Box $g 470 585 430 76 "Feign 分页聚合" "reservation / venue 分页 PAGE_SIZE=100" "external"
Draw-Diamond $g 1060 623 290 94 "分页参数符合 @Max(100)？"
Draw-Box $g 1260 585 300 76 "本地聚合并输出 ECharts" "categories / values；StatsOverviewVO" "start"
Draw-Box $g 910 715 300 60 "BUG-3：分页500被拒绝返回503" "修复为100后恢复200" "error"
Draw-Arrow $g 410 623 470 623 ""
Draw-Arrow $g 900 623 915 623 ""
Draw-Arrow $g 1205 623 1260 623 "是"
Draw-Arrow $g 1060 670 1060 715 "否" "#C0392B"

Draw-Box $g 40 835 320 74 "生成每日快照" "POST /api/stats/snapshot" "start"
Draw-Box $g 430 835 390 74 "按场馆聚合预约/签到/平均分" "stat_date + venue_id" "normal"
Draw-Box $g 890 835 420 74 "ON DUPLICATE KEY UPDATE" "uk_date_venue；重复执行幂等" "state"
Draw-Box $g 1350 835 100 74 "返回" "" "start"
Draw-Arrow $g 360 872 430 872 ""
Draw-Arrow $g 820 872 890 872 ""
Draw-Arrow $g 1310 872 1350 872 ""

Draw-Note $g 40 950 1510 104 "条件分支与异常路径：未完成预约评价409；评价人匹配失败或预约人越权403；score 非1~5返回400；同一预约重复评价409；Feign异常或分页超限返回503。`n跨服务调用：feedback-service → reservation-service（详情/分页）、→ venue-service（场馆详情/分页）；统计服务再写回本地 stat_snapshot。" "#F4F7FB" "#BDD7EE"
Draw-TextBlock $g "图类型：核心业务流程图 ｜ 对应模块：feedback-service ｜ 图说明依据：FeedbackController/StatsController/StatsServiceImpl/FeedbackMapper/StatSnapshotMapper" "Microsoft YaHei" 14 $false "#667085" 40 1070 1500 28 "left" "center"
Save-Diagram $c "feedback-flow.png"

$c = New-Diagram 1600 1160 "feedback-service 核心业务 UML 设计图" "UML 时序图 ｜ 主责：B ｜ 协作：A ｜ 展示评价校验、跨服务聚合与异常路径"
$g = $c.Graphics
$xs = Draw-SequenceBase $g @(
    @{ X = 110; Title = "Gateway / Client"; Kind = "external" },
    @{ X = 340; Title = "Feedback`nController"; Kind = "normal" },
    @{ X = 595; Title = "Feedback`nServiceImpl"; Kind = "normal" },
    @{ X = 845; Title = "ReservationClient"; Kind = "external" },
    @{ X = 1085; Title = "VenueClient"; Kind = "external" },
    @{ X = 1300; Title = "FeedbackMapper"; Kind = "normal" },
    @{ X = 1480; Title = "MySQL"; Kind = "normal" }
) 120 1040
Draw-SeqMessage $g $xs 0 1 205 "POST /api/feedback（reservationId, userId, score, content）"
Draw-SeqMessage $g $xs 1 2 248 "create(FeedbackCreateDTO)"
Draw-SeqMessage $g $xs 2 3 291 "getReservation(reservationId)"
Draw-SeqMessage $g $xs 3 2 334 "ReservationDTO(status, userId, venueId)" "return"
Draw-SeqFrame $g 180 365 1360 132 "alt 评价校验与异常返回"
Draw-SeqMessage $g $xs 2 1 410 "非 COMPLETED：409；userId 不匹配：403；score 非法：400" "return" "#C0392B"
Draw-SeqMessage $g $xs 2 1 470 "重复评价：uk_reservation_user 冲突返回409" "return" "#C0392B"
Draw-SeqMessage $g $xs 2 4 515 "getVenue / listVenues（统计时）"
Draw-SeqMessage $g $xs 4 2 557 "VenueDTO / 分页结果" "return"
Draw-SeqMessage $g $xs 2 5 645 "insert(Feedback)"
Draw-SeqMessage $g $xs 5 6 685 "INSERT feedback"
Draw-SeqMessage $g $xs 2 1 735 "Result.success(FeedbackVO)" "return"
Draw-SeqFrame $g 180 760 1360 160 "alt 统计聚合与 BUG-3 回归"
Draw-SeqMessage $g $xs 2 3 805 "listReservations(page, PAGE_SIZE=100)"
Draw-SeqMessage $g $xs 2 4 843 "listVenues(page, PAGE_SIZE=100)"
Draw-SeqMessage $g $xs 2 5 881 "selectAverageScore / countByScore / selectAverageScoreByVenue"
Draw-SeqMessage $g $xs 2 1 915 "Feign 失败返回503；修复后返回概览或 categories/values" "return"
Draw-Note $g 40 955 1510 85 "条件与异常：状态非 COMPLETED、重复评价返回409；评价人越权返回403；score 非法返回400；Feign 分页失败返回503。`n快照：StatsServiceImpl -> StatSnapshotMapper.upsert -> stat_snapshot，依赖 uk_date_venue 执行 ON DUPLICATE KEY UPDATE，重复执行幂等。" "#F4F7FB" "#BDD7EE"
Save-Diagram $c "feedback-sequence.png"

# -----------------------------------------------------------------------------
# 5. gateway-service (common)
# -----------------------------------------------------------------------------
$c = New-Diagram 1600 1080 "gateway-service 核心业务流程图" "公共模块：A 主责，B 协助 ｜ 路由状态：请求接收→路由匹配→实例发现→转发/失败"
$g = $c.Graphics
Draw-Box $g 40 130 220 70 "HTTP 请求进入" "客户端 / Swagger / 脚本" "start"
Draw-Diamond $g 455 165 230 90 "OPTIONS 预检？"
Draw-Box $g 620 130 280 70 "返回 CORS 200" "allowedOriginPatterns=*" "start"
Draw-Arrow $g 260 165 340 165 ""
Draw-Arrow $g 570 165 620 165 "是" "#2E7D32"
Draw-PolyArrow $g @(
    (New-Object System.Drawing.PointF -ArgumentList 455,210),
    (New-Object System.Drawing.PointF -ArgumentList 455,240),
    (New-Object System.Drawing.PointF -ArgumentList 180,240),
    (New-Object System.Drawing.PointF -ArgumentList 180,270)
) "否"

Draw-Box $g 40 270 280 70 "GlobalFilter" "RequestLogGlobalFilter 记录 URI/耗时"
Draw-Diamond $g 520 305 260 92 "匹配路由 Path=/api/...？"
Draw-Box $g 760 270 690 70 "6 条 lb:// 路由" "/api/users、/api/venues、/api/categories、/api/reservations、/api/feedback、/api/stats"
Draw-Box $g 400 380 240 58 "返回 404" "无匹配路由" "error"
Draw-Arrow $g 320 305 390 305 ""
Draw-Arrow $g 650 305 760 305 "是"
Draw-Arrow $g 520 351 520 380 "否" "#C0392B"

Draw-Box $g 40 485 400 80 "MultiGroupReactiveDiscoveryClient" "Gateway 查询组顺序：zqw151 → yjx144" "external"
Draw-Box $g 500 485 360 80 "Nacos NamingService" "selectInstances(serviceId, group, true)" "external"
Draw-Diamond $g 1060 525 260 90 "发现健康实例？"
Draw-Box $g 1250 490 270 70 "返回 503" "无可用实例" "error"
Draw-PolyArrow $g @(
    (New-Object System.Drawing.PointF -ArgumentList 1105,340),
    (New-Object System.Drawing.PointF -ArgumentList 1105,440),
    (New-Object System.Drawing.PointF -ArgumentList 240,440),
    (New-Object System.Drawing.PointF -ArgumentList 240,485)
) "按 serviceId 查询实例"
Draw-Arrow $g 440 525 500 525 ""
Draw-Arrow $g 860 525 930 525 ""
Draw-Arrow $g 1190 525 1250 525 "否" "#C0392B"

Draw-Box $g 760 630 380 78 "LoadBalancer 选择实例并转发" "lb://serviceId；目标服务返回 Result<T>" "start"
Draw-Arrow $g 1060 570 1060 630 "是"
Draw-Box $g 760 755 380 78 "返回 JSON 响应并记录日志" "GlobalFilter 记录耗时；下游业务异常透传业务码" "start"
Draw-Arrow $g 950 708 950 755 ""
Draw-Note $g 50 630 580 90 "分组路由结果：zqw151 包含 user-service、venue-service、gateway-service；`nyjx144 包含 reservation-service、feedback-service。Gateway 以两个分组并行查找实例。" "#F4F7FB" "#BDD7EE"
Draw-Note $g 1210 630 330 90 "异常与分支：路径不匹配返回404；实例列表为空返回503；OPTIONS 预检直接返回200；下游业务异常以 Result.code 返回。" "#FFF4E5" "#F4B183"

Draw-Note $g 40 875 1510 88 "状态转换：请求接收（Received）→路由匹配（RouteMatched）→实例发现（InstanceResolved）→转发成功（Forwarded）/失败（Failed 404/503）。`n跨服务调用：Client → Gateway → Nacos/DiscoveryClient → 目标业务服务；Gateway 不持有数据库，A 主责网关实现与公共测试，B 协助复核混合分组联调。" "#F4F7FB" "#BDD7EE"
Draw-TextBlock $g "图类型：核心业务流程图 ｜ 对应模块：gateway-service（公共）｜ 图说明依据：application.yml/RequestLogGlobalFilter/MultiGroupReactiveDiscoveryConfiguration" "Microsoft YaHei" 14 $false "#667085" 40 975 1500 28 "left" "center"
Save-Diagram $c "gateway-flow.png"

$c = New-Diagram 1600 1100 "gateway-service 核心业务 UML 设计图" "UML 时序图 ｜ 公共模块：A 主责，B 协助 ｜ 展示路由、CORS、多分组发现与异常"
$g = $c.Graphics
$xs = Draw-SequenceBase $g @(
    @{ X = 110; Title = "Client"; Kind = "external" },
    @{ X = 335; Title = "Gateway + CORS"; Kind = "normal" },
    @{ X = 575; Title = "GlobalFilter +`nRoute"; Kind = "normal" },
    @{ X = 825; Title = "LoadBalancer lb://"; Kind = "normal" },
    @{ X = 1070; Title = "MultiGroup`nDiscovery"; Kind = "normal" },
    @{ X = 1310; Title = "Nacos"; Kind = "external" },
    @{ X = 1500; Title = "业务服务"; Kind = "external" }
) 120 1020
Draw-SeqMessage $g $xs 0 1 210 "HTTP GET /api/venues 或 /api/reservations/1"
Draw-SeqFrame $g 170 235 1360 75 "alt 条件分支：CORS 预检"
Draw-SeqMessage $g $xs 1 0 278 "OPTIONS：Access-Control-Allow-Origin/Methods=200" "return" "#2E7D32"
Draw-SeqMessage $g $xs 1 2 345 "GlobalFilter：记录 HTTP 方法、URI、耗时"
Draw-SeqMessage $g $xs 2 3 390 "Predicate 匹配路由：lb://serviceId"
Draw-SeqMessage $g $xs 3 4 435 "getInstances(serviceId)"
Draw-SeqMessage $g $xs 4 5 480 "selectInstances(group=zqw151 / yjx144, healthyOnly=true)"
Draw-SeqMessage $g $xs 5 4 525 "Healthy instances" "return"
Draw-SeqMessage $g $xs 4 3 570 "ServiceInstance list" "return"
Draw-SeqFrame $g 170 600 1360 130 "alt 异常分支"
Draw-SeqMessage $g $xs 3 1 640 "路径未匹配：404；无可用实例：503" "return" "#C0392B"
Draw-SeqMessage $g $xs 3 6 715 "lb:// 转发请求到目标服务"
Draw-SeqMessage $g $xs 6 3 755 "Result<T> JSON（200/4xx/5xx 业务码）" "return"
Draw-SeqMessage $g $xs 3 1 795 "Gateway 响应并记录耗时" "return"
Draw-SeqMessage $g $xs 1 0 840 "HTTP 响应返回客户端" "return"
Draw-Note $g 40 900 1510 100 "状态转换：请求接收→路由匹配→实例发现→转发成功/失败（404/503）；CORS OPTIONS 直接返回200。`n跨服务调用：Client → Gateway → Nacos（zqw151/yjx144 两组查询）→ user/venue/reservation/feedback；公共模块 A 主责，B 协助复核。" "#F4F7FB" "#BDD7EE"
Save-Diagram $c "gateway-sequence.png"
