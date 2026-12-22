"""Regenerate original launcher artwork with uv run --with pillow tool/icons.py."""
from math import cos, sin, pi
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SIZE = 2048
GOLD = '#ffda98'
MINT = '#80eace'

def mark() -> Image.Image:
    canvas = Image.new('RGB', (SIZE, SIZE), '#0b181d')
    halo = Image.new('L', canvas.size)
    brush = ImageDraw.Draw(halo)
    brush.ellipse((250, -240, 1740, 1390), fill=214)
    canvas.paste('#1a5556', (0,0,SIZE,SIZE), halo.filter(ImageFilter.GaussianBlur(390)))
    draw = ImageDraw.Draw(canvas)
    def star(x: float, y: float, radius: float) -> None:
        points = [(x+cos(pi*k/4)*radius*(.31 if k%2 else 1),y+sin(pi*k/4)*radius*(.31 if k%2 else 1)) for k in range(8)]
        draw.polygon(points, fill=GOLD)
    star(1024,480,242)
    for row in range(3):
        width = 288+row*160
        y = 1020+row*219
        color = MINT if row==1 else GOLD
        for sign in (-1,1):
            points = []
            for n in range(121):
                t = n/120
                points.append((1024+sign*(width*t*t+2*(1-t)*t*148),y-270*(1-t)**2+35*t*(1-t)))
            draw.line(points,fill=color,width=97,joint='curve')
            for x,yy in (points[0],points[-1]):
                draw.ellipse((x-48,yy-48,x+48,yy+48),fill=color)
    draw.ellipse((945,1543,1103,1701),fill=GOLD)
    star(521,695,59)
    star(1557,842,90)
    return canvas

def resized(source: Image.Image, length: int) -> Image.Image:
    return source.resize((length,length),Image.Resampling.LANCZOS)

def main() -> None:
    source = mark()
    icons = ROOT/'ios/Runner/Assets.xcassets'
    targets = [*list((ROOT/'web/icons').glob('Icon-*.png')), *list((icons/'AppIcon.appiconset').glob('Icon-App-*.png')), *list((ROOT/'android/app/src/main/res').glob('mipmap-*/ic_launcher.png'))]
    for file in targets:
        with Image.open(file) as old:
            width = old.width
        resized(source,width).save(file,optimize=True)
    resized(source,64).save(ROOT/'web/favicon.png')
    for scale in range(1,4):
        picture = resized(source,112*scale).convert('RGBA')
        mask = Image.new('L',picture.size)
        ImageDraw.Draw(mask).rounded_rectangle((0,0,picture.width-1,picture.height-1),radius=scale*24,fill=255)
        picture.putalpha(mask)
        suffix = '' if scale==1 else f'@{scale}x'
        picture.save(icons/'LaunchImage.imageset'/f'LaunchImage{suffix}.png')
    resized(source,256).save(ROOT/'windows/runner/resources/app_icon.ico',sizes=[(n,n) for n in [16,24,32,48,64,128,256]])
    print(f'Branded {len(targets)} launcher PNGs, favicon, Windows ICO and 3 launch sizes')

if __name__ == '__main__':
    main()
