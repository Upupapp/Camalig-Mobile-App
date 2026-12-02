# Draws the sample document pictures the in-app demo opens (assets/demo_files/).
#
#   powershell -File tool/demo_documents/generate_images.ps1   (from Camalig-Mobile-App/)
#
# SYNTHETIC. Plain paper layouts, made out to the demo resident and stamped
# "SAMPLE - DEMO ONLY"; the ID's portrait is the AI-generated demo face
# (assets/images/demo/resident.jpg). They copy no real agency's design.
# Never replace them with photos of real documents: this repository is public.
Add-Type -AssemblyName System.Drawing
$out = Join-Path (Get-Location) 'assets\demo_files'
New-Item -ItemType Directory -Force $out | Out-Null
$navy = [System.Drawing.Color]::FromArgb(9, 41, 95)
$gold = [System.Drawing.Color]::FromArgb(217, 161, 61)
$ink = [System.Drawing.Color]::FromArgb(51, 65, 85)
$paper = [System.Drawing.Color]::FromArgb(250, 250, 246)
$red = [System.Drawing.Color]::FromArgb(70, 217, 54, 54)
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object System.Drawing.Imaging.EncoderParameters 1
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 82L

function New-Sheet($w, $h) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
  $g.Clear($paper)
  return @($bmp, $g)
}
function Write-Text($g, $text, $size, $color, $x, $y, [switch]$bold) {
  $style = if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
  $font = New-Object System.Drawing.Font('Segoe UI', $size, $style, [System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawString($text, $font, (New-Object System.Drawing.SolidBrush $color), $x, $y)
  $font.Dispose()
}
function Add-Stamp($g, $w, $h) {
  $g.TranslateTransform($w / 2, $h / 2); $g.RotateTransform(-28)
  $font = New-Object System.Drawing.Font('Segoe UI', [int]($w / 11), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
  $sf = New-Object System.Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
  $g.DrawString('SAMPLE - DEMO ONLY', $font, (New-Object System.Drawing.SolidBrush $red), 0, 0, $sf)
  $g.ResetTransform(); $font.Dispose()
}
function Save-Sheet($pair, $name, $w, $h) {
  Add-Stamp $pair[1] $w $h
  $path = Join-Path $out $name
  $pair[0].Save($path, $enc, $ep); $pair[1].Dispose(); $pair[0].Dispose()
  '{0} {1:N0} KB' -f $name, ((Get-Item $path).Length / 1KB)
}
function Write-Lines($g, $lines, $x, $y, $step) {
  foreach ($l in $lines) {
    Write-Text $g $l[0] 26 $ink $x $y
    Write-Text $g $l[1] 26 ([System.Drawing.Color]::Black) ($x + 330) $y -bold
    $y += $step
  }
}
function Write-Header($g, $w, $office, $title) {
  $g.FillRectangle((New-Object System.Drawing.SolidBrush $navy), 0, 0, $w, 120)
  Write-Text $g 'MUNICIPALITY OF CAMALIG - ALBAY' 24 $gold 40 22
  Write-Text $g $office 32 ([System.Drawing.Color]::White) 40 58 -bold
  Write-Text $g $title 40 $navy 40 160 -bold
  $g.FillRectangle((New-Object System.Drawing.SolidBrush $gold), 40, 220, $w - 80, 4)
}

# A sample ID card (no real agency's design).
$w = 1000; $h = 630; $s = New-Sheet $w $h; $g = $s[1]
$g.FillRectangle((New-Object System.Drawing.SolidBrush $navy), 0, 0, $w, 110)
Write-Text $g 'SAMPLE IDENTIFICATION CARD' 34 ([System.Drawing.Color]::White) 40 22 -bold
Write-Text $g 'For the Camalig Mobile demo only' 22 $gold 40 66
$photo = [System.Drawing.Image]::FromFile((Join-Path (Get-Location) 'assets\images\demo\resident.jpg'))
$g.DrawImage($photo, 40, 150, 250, 250); $photo.Dispose()
$g.DrawRectangle((New-Object System.Drawing.Pen $gold, 4), 40, 150, 250, 250)
Write-Lines $g @(@('Last name', 'DELA CRUZ'), @('Given names', 'JUAN SANTOS'), @('Date of birth', '1990 (sample)'), @('Address', 'Brgy. Tumpa, Camalig, Albay'), @('ID No.', '0000-0000-0000-0000')) 330 160 50
Write-Text $g 'Not a valid government ID.' 22 $ink 40 560
Save-Sheet $s 'sample-id.jpg' $w $h

# A utility bill.
$w = 1000; $h = 1300; $s = New-Sheet $w $h; $g = $s[1]
Write-Header $g $w 'Sample Electric Service' 'STATEMENT OF ACCOUNT'
Write-Lines $g @(@('Account name', 'JUAN S. DELA CRUZ'), @('Service address', 'Purok 3, Brgy. Tumpa'), @('Billing period', 'Last month'), @('kWh used', '86'), @('Amount due', 'PHP 1,042.50'), @('Due date', 'Within 9 days')) 40 270 64
Write-Text $g 'Proof of residency sample. Not a real bill.' 22 $ink 40 1220
Save-Sheet $s 'utility-bill.jpg' $w $h

# A hospital statement of account.
$w = 1000; $h = 1300; $s = New-Sheet $w $h; $g = $s[1]
Write-Header $g $w 'Camalig Rural Health Unit' 'STATEMENT OF ACCOUNT'
Write-Lines $g @(@('Patient', 'JUAN S. DELA CRUZ'), @('Room and board', 'PHP 3,600.00'), @('Laboratory', 'PHP 1,850.00'), @('Medicines', 'PHP 4,215.00'), @('Professional fee', 'PHP 2,500.00'), @('Total due', 'PHP 12,165.00')) 40 270 64
Write-Text $g 'Sample statement. Not a real bill.' 22 $ink 40 1220
Save-Sheet $s 'statement-of-account.jpg' $w $h

# An official receipt.
$w = 1000; $h = 900; $s = New-Sheet $w $h; $g = $s[1]
Write-Header $g $w "Municipal Treasurer's Office" 'OFFICIAL RECEIPT'
Write-Lines $g @(@('Received from', 'JUAN S. DELA CRUZ'), @('Nature of payment', 'Real property tax'), @('Amount', 'PHP 480.00'), @('O.R. No.', '0000000 (sample)')) 40 270 64
Write-Text $g 'Sample receipt. Not valid as proof of payment.' 22 $ink 40 830
Save-Sheet $s 'official-receipt.jpg' $w $h

# A community tax certificate (cedula).
$w = 1000; $h = 900; $s = New-Sheet $w $h; $g = $s[1]
Write-Header $g $w "Municipal Treasurer's Office" 'COMMUNITY TAX CERTIFICATE'
Write-Lines $g @(@('Name', 'DELA CRUZ, JUAN S.'), @('Address', 'Brgy. Tumpa, Camalig'), @('Occupation', 'Farmer'), @('Total paid', 'PHP 55.00'), @('CTC No.', '00000000 (sample)')) 40 270 64
Write-Text $g 'Sample certificate. Not a valid cedula.' 22 $ink 40 830
Save-Sheet $s 'cedula.jpg' $w $h

# An RSBSA (Registry System for Basic Sectors in Agriculture) registration card.
$w = 1000; $h = 630; $s = New-Sheet $w $h; $g = $s[1]
$g.FillRectangle((New-Object System.Drawing.SolidBrush $navy), 0, 0, $w, 110)
Write-Text $g 'RSBSA REGISTRATION (SAMPLE)' 34 ([System.Drawing.Color]::White) 40 22 -bold
Write-Text $g 'Registry System for Basic Sectors in Agriculture - Municipal Agriculture Office, Camalig' 20 $gold 40 66
Write-Lines $g @(@('Name', 'JUAN S. DELA CRUZ'), @('Barangay', 'Tumpa'), @('Sector', 'Farmer'), @('Crops', 'Rice, abaca'), @('Reg. No.', '00-00-00-000-00000 (sample)')) 40 160 60
Write-Text $g 'Not a valid registration.' 22 $ink 40 560
Save-Sheet $s 'rsbsa-registration.jpg' $w $h
