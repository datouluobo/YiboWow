# Encode the existing design background as an uncompressed 24-bit WoW texture.
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot
$source = [Drawing.Image]::FromFile((Join-Path $root 'Docs/预设对照/court.png'))
$format = [Drawing.Imaging.PixelFormat]::Format24bppRgb
$bitmap = [Drawing.Bitmap]::new(1024,512,$format)
$graphics = [Drawing.Graphics]::FromImage($bitmap)
try {
    $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.DrawImage($source,0,0,1024,512)
    $data = $bitmap.LockBits([Drawing.Rectangle]::new(0,0,1024,512),[Drawing.Imaging.ImageLockMode]::ReadOnly,$format)
    $bytes = [byte[]]::new(18+1024*512*3)
    $bytes[2]=2
    $bytes[13]=4
    $bytes[15]=2
    $bytes[16]=24
    for ($i=0; $i -lt 512; $i++) {
        [Runtime.InteropServices.Marshal]::Copy([IntPtr]::Add($data.Scan0,(511-$i)*$data.Stride),$bytes,18+$i*3072,3072)
    }
    $bitmap.UnlockBits($data)
    [IO.File]::WriteAllBytes((Join-Path $root 'Media/Court.tga'),$bytes)
} finally {
    $graphics.Dispose()
    $bitmap.Dispose()
    $source.Dispose()
}
