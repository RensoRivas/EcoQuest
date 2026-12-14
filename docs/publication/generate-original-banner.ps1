# Original geometric placeholder for EcoQuest. No source images, fonts or icons.
# Regenerates the 272 x 110 PNG using only System.Drawing primitives on Windows.
param([string]$OutputPath = 'assets/images/login_banner.png')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$canvas = [Drawing.Bitmap]::new(272,110)
$graphics = [Drawing.Graphics]::FromImage($canvas)
$disposables = [Collections.Generic.List[IDisposable]]::new()
function Brush([string]$color) {
  $item = [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml($color))
  $disposables.Add($item)
  return $item
}
try {
  $graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $graphics.Clear([Drawing.ColorTranslator]::FromHtml('#EAF7F0'))
  $graphics.FillEllipse((Brush '#D1EBD9'),196,-28,104,104)
  $graphics.FillEllipse((Brush '#FFF2BE'),218,12,17,17)
  $mountain = [Drawing.Drawing2D.GraphicsPath]::new()
  $disposables.Add($mountain)
  $mountain.AddPolygon([Drawing.PointF[]]@(
    [Drawing.PointF]::new(-15,82),[Drawing.PointF]::new(49,27),
    [Drawing.PointF]::new(84,61),[Drawing.PointF]::new(125,37),
    [Drawing.PointF]::new(195,90)))
  $graphics.FillPath((Brush '#B8DCC5'),$mountain)
  $graphics.FillEllipse((Brush '#72B48C'),-35,65,210,73)
  $graphics.FillRectangle((Brush '#F7FBF5'),0,96,272,14)
  # Distinctive three-bin composition, defined only by geometric coordinates.
  $bins = @(@{x=112;color='#438FBC'},@{x=155;color='#E3B54B'},@{x=198;color='#2B7755'})
  foreach($bin in $bins) {
    $x=[int]$bin.x
    $graphics.FillEllipse((Brush '#D6E4DA'),($x-2),95,36,5)
    $graphics.FillRectangle((Brush $bin.color),$x,56,31,40)
    $graphics.FillRectangle((Brush '#245A43'),($x-2),51,35,5)
    $graphics.FillRectangle((Brush '#F4FFF7'),($x+10),65,11,4)
    $graphics.FillRectangle((Brush '#245A43'),($x+3),94,5,5)
    $graphics.FillRectangle((Brush '#245A43'),($x+23),94,5,5)
  }
  $graphics.FillRectangle((Brush '#69563D'),39,73,5,23)
  $graphics.FillEllipse((Brush '#23684C'),25,51,31,31)
  $graphics.FillEllipse((Brush '#32875D'),35,42,26,30)
  $graphics.FillEllipse((Brush '#7EBF91'),26,51,14,14)
  $canvas.Save($OutputPath,[Drawing.Imaging.ImageFormat]::Png)
} finally {
  $graphics.Dispose()
  $canvas.Dispose()
  foreach($item in $disposables){$item.Dispose()}
}
