# Genera los logos de la página a partir del logo original en la raíz:
#   assets/img/logo.png  logo completo recortado, con el blanco convertido en transparencia
#   assets/img/logo.jpg  logo sobre blanco a 1200x630, para og:image
#   assets/img/icon.png  solo la "O" con el brote, 256x256, para favicon / apple-touch-icon
# Uso:  powershell -ExecutionPolicy Bypass -File tools\build-logo.ps1

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class LogoTools {
  static byte[] Read(Bitmap b, out BitmapData d) {
    d = b.LockBits(new Rectangle(0,0,b.Width,b.Height), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    var px = new byte[d.Stride*b.Height]; Marshal.Copy(d.Scan0, px, 0, px.Length); return px;
  }
  // Caja que contiene los píxeles que no son casi blancos.
  public static Rectangle Bounds(Bitmap b, Rectangle area) {
    BitmapData d; var px = Read(b, out d); b.UnlockBits(d);
    int x0=int.MaxValue,y0=int.MaxValue,x1=-1,y1=-1;
    for (int y=area.Top;y<area.Bottom;y++) for (int x=area.Left;x<area.Right;x++) {
      int i=y*d.Stride+x*4; int m=Math.Min(px[i],Math.Min(px[i+1],px[i+2]));
      if (px[i+3]>40 && m<200) { if(x<x0)x0=x; if(x>x1)x1=x; if(y<y0)y0=y; if(y>y1)y1=y; }
    }
    return Rectangle.FromLTRB(x0,y0,x1+1,y1+1);
  }
  // Convierte el blanco en transparencia y recupera el color original de los bordes suavizados.
  public static void WhiteToAlpha(Bitmap b) {
    BitmapData d; var px = Read(b, out d);
    for (int i=0;i<px.Length;i+=4) {
      int m=Math.Min(px[i],Math.Min(px[i+1],px[i+2]));
      double a=Math.Min(1.0,(255-m)/255.0*2.2);
      if (a<0.03) { px[i]=px[i+1]=px[i+2]=px[i+3]=0; continue; }
      for (int c=0;c<3;c++) { double v=(px[i+c]-(1-a)*255)/a; px[i+c]=(byte)Math.Max(0,Math.Min(255,v)); }
      px[i+3]=(byte)(a*255*px[i+3]/255);
    }
    Marshal.Copy(px,0,d.Scan0,px.Length); b.UnlockBits(d);
  }
}
"@

$root = Split-Path $PSScriptRoot -Parent
$srcPath = Join-Path $root 'Logo minimalista de bolsa SMH Store.png'
$out = Join-Path $root 'assets\img'
$src = New-Object System.Drawing.Bitmap $srcPath

function New-Canvas($w, $h, $bg) {
  $c = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($c)
  $g.InterpolationMode = 'HighQualityBicubic'; $g.SmoothingMode = 'HighQuality'; $g.PixelOffsetMode = 'HighQuality'
  $g.Clear($bg)
  return @($c, $g)
}
function Draw-Fit($g, $img, $crop, $boxX, $boxY, $boxW, $boxH) {
  $s = [Math]::Min($boxW / $crop.Width, $boxH / $crop.Height)
  $w = [int]($crop.Width * $s); $h = [int]($crop.Height * $s)
  $dst = New-Object System.Drawing.Rectangle ([int]($boxX + ($boxW - $w) / 2)), ([int]($boxY + ($boxH - $h) / 2)), $w, $h
  $g.DrawImage($img, $dst, $crop, [System.Drawing.GraphicsUnit]::Pixel)
}
function Save-Jpeg($bmp, $path, $q) {
  $enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
  $p = New-Object System.Drawing.Imaging.EncoderParameters 1
  $p.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]$q)
  $bmp.Save($path, $enc, $p)
}

$full = [LogoTools]::Bounds($src, ([System.Drawing.Rectangle]::new(0, 0, $src.Width, $src.Height)))
$full.Inflate(6, 6); $full.Intersect(([System.Drawing.Rectangle]::new(0, 0, $src.Width, $src.Height)))
# La "O" con el brote ocupa la franja izquierda, antes de "rigen" y de "tienda".
$bag = [LogoTools]::Bounds($src, ([System.Drawing.Rectangle]::new(0, 0, [int]($src.Width * 0.335), $src.Height)))

# logo.png: transparente, 1200 px de ancho
$w = 1200; $h = [int]($full.Height * $w / $full.Width)
$c, $g = New-Canvas $w $h ([System.Drawing.Color]::White)
Draw-Fit $g $src $full 0 0 $w $h
[LogoTools]::WhiteToAlpha($c)
$c.Save((Join-Path $out 'logo.png'), [System.Drawing.Imaging.ImageFormat]::Png)
"logo.png  {0}x{1}" -f $w, $h
$g.Dispose(); $c.Dispose()

# logo.jpg: 1200x630 sobre blanco
$c, $g = New-Canvas 1200 630 ([System.Drawing.Color]::White)
Draw-Fit $g $src $full 150 60 900 510
Save-Jpeg $c (Join-Path $out 'logo.jpg') 90
"logo.jpg  1200x630"
$g.Dispose(); $c.Dispose()

# icon.png: la "O" con el brote, 256x256 sobre blanco
$c, $g = New-Canvas 256 256 ([System.Drawing.Color]::White)
Draw-Fit $g $src $bag 14 14 228 228
$c.Save((Join-Path $out 'icon.png'), [System.Drawing.Imaging.ImageFormat]::Png)
"icon.png  256x256"
$g.Dispose(); $c.Dispose(); $src.Dispose()
