# Placeholder promo posters for Camalig Mobile (2026-12-01; Camalig palette 2026-12-02). Windows only
# (System.Drawing, Segoe UI and Segoe Fluent Icons). See README.md here.
#
#   powershell -NoProfile -File tool\placeholder_posters\posters.ps1
#
# Writes straight over the six posters in assets/images/ unless -OutDir is given.
param([string]$OutDir)
$sp = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $OutDir) { $OutDir = (Resolve-Path (Join-Path $sp '..\..\assets\images')).Path }
Add-Type -ReferencedAssemblies System.Drawing -Path "$sp\PosterTool.cs"
$seal = "$sp\camalig-seal-source.png"

function G([string]$hex) { [string][char][Convert]::ToInt32($hex, 16) }
function T($glyph, $label, $bg, $sub = $null) { $t = New-Object Tile; $t.Glyph = (G $glyph); $t.Label = $label; $t.Bg = $bg; $t.Sub = $sub; $t }
$Navy = [PosterTool]::Navy; $Blue = [PosterTool]::BlueFill; $Gold = [PosterTool]::Gold; $Green = [PosterTool]::Green; $Red = [PosterTool]::Red
$Cloud = [PosterTool]::Cloud

function P($file, $chip, $lead, $title, $sub, $tiles, $cardGlyph, $cardBold, $cardText, $accent, $cardBg, $hero = $false) {
  $s = New-Object PosterSpec
  $s.OutPath = Join-Path $OutDir $file; $s.Chip = $chip; $s.Lead = $lead; $s.Title = $title; $s.HeroLead = $hero
  $s.Subtitle = $sub; $s.Tiles = $tiles; $s.CardGlyph = (G $cardGlyph); $s.CardBold = $cardBold; $s.CardText = $cardText
  $s.Accent = $accent; $s.CardBg = $cardBg
  [PosterTool]::Render($s, $seal)
  "wrote $file"
}

P 'Home_Banner.png' 'ANG OPISYAL NA APP' 'Maligayang Pagdating sa' 'CAMALIG!' 'Ang opisyal na app ng Bayan ng Camalig, Albay' @(
  (T 'E8A5' 'Madaling Serbisyo' $Blue 'para sa mamamayan'),
  (T 'EB51' 'Tulong at Serbisyo' $Green 'maaasahan'),
  (T 'E789' 'Balita at Abiso' $Gold 'mula sa bayan'),
  (T 'EA18' 'Ligtas. Maaasahan.' $Navy 'para sa lahat')
) 'E716' 'Isang app para sa bawat taga-Camalig.' 'Dokumento, tulong, balita at emergency: nasa iyong kamay.' $Blue $Cloud $true

P 'Dokyu Tab.png' 'DOKYU' 'Dokyu:' "Serbisyong Dokumento,`nMas Madali" "Mag-request at kumuha ng iba't ibang dokumento mula sa ating bayan: mabilis, madali, at walang hassle." @(
  (T 'E8A5' 'Barangay Clearance' $Blue),
  (T 'E719' 'Business Permit' $Green),
  (T 'EB95' 'Certificates / Civil Documents' $Gold),
  (T 'E8B7' 'Other Municipal Documents' $Navy)
) 'EADF' 'Dokumento mo, serbisyo namin.' 'Mas mabilis na proseso, mas maayos na serbisyo.' $Blue $Cloud

P 'Tulong Tab.png' 'TULONG' 'Tulong:' "Para sa Bawat`nTaga-Camalig" 'Makiisa para sa mas maalagang komunidad. Kami ay nandito upang tumulong sa inyong mga pangangailangan.' @(
  (T 'E825' 'Financial Assistance' $Blue),
  (T 'E95E' 'Medical Assistance' $Red),
  (T 'E7BE' 'Educational Assistance' $Gold),
  (T 'E716' 'Social Welfare at Iba Pa' $Green)
) 'EB51' 'Tulong mula sa LGU.' 'Walang maiiwan: kahit sino, kahit kailan.' ([PosterTool]::C('B46617')) ([PosterTool]::C('FFF8E5'))

P 'Balita Tab.png' 'BALITA' 'Balita:' "Laging Updated,`nLaging Handang Magsilbi" 'Manatili sa tamang impormasyon tungkol sa mga anunsyo, balita, kaganapan, at programa ng ating bayan.' @(
  (T 'E789' 'Anunsyo at Opisyal na Abiso' $Blue),
  (T 'E787' 'Mga Kaganapan at Aktibidad' $Green),
  (T 'F57E' 'Balita at Updates' $Gold),
  (T 'E946' 'LGU Programs at Impormasyon' $Navy)
) 'F57E' 'Tamang balita, maagang alam.' 'Mas ligtas, mas handa ang bawat pamilya.' $Blue $Cloud

P 'Balita tab_Events.png' 'MGA KAGANAPAN' 'Mga Kaganapan' "at Aktibidad sa Camalig" 'Alamin ang mga paparating na event, selebrasyon, at aktibidad sa ating bayan.' @(
  (T 'F133' 'Pista at Selebrasyon' $Gold),
  (T 'E716' 'Aktibidad ng Komunidad' $Green),
  (T 'E734' 'Palakasan at Patimpalak' $Blue),
  (T 'E8D6' 'Kultura at Sining' $Navy)
) 'E787' 'Makilahok.' 'Maging bahagi ng mga espesyal na okasyon sa Camalig.' ([PosterTool]::C('B46617')) ([PosterTool]::C('FFF8E5'))

P 'Emergency.png' 'EMERGENCY' 'Emergency:' "Agarang Tulong,`nLigtas na Komunidad" 'Mabilis na access sa emergency services para sa iyong kaligtasan at kapayapaan ng isip.' @(
  (T 'E717' 'Emergency Hotline' $Red),
  (T 'E95E' 'Medical Assistance' $Blue),
  (T 'E7BA' 'Disaster Response' $Gold),
  (T 'ECAD' 'Fire Incident' $Red)
) 'EA18' 'Handa ang Camalig LGU.' 'Para protektahan at magserbisyo. Tawagan. Mag-report. Maging ligtas.' $Red ([PosterTool]::C('FDF1F1'))
