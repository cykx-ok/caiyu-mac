import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as xml
from pathlib import Path

resources = Path(sys.argv[1])
source = xml.parse('docs/caiyu/banner.svg')
namespace = '{http://www.w3.org/2000/svg}'
has_rsvg = shutil.which('rsvg-convert') is not None


def rasterize(svg_bytes, out_path, width):
    if has_rsvg:
        subprocess.run(['rsvg-convert', '-w', str(width), '-o', str(out_path)], input=svg_bytes, check=True)
        return
    # macOS built-in QuickLook fallback when librsvg is not installed.
    with tempfile.TemporaryDirectory() as folder:
        folder_path = Path(folder)
        svg_file = folder_path / 'art.svg'
        svg_file.write_bytes(svg_bytes)
        subprocess.run(['qlmanage', '-t', '-s', str(width), '-o', folder, str(svg_file)],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        produced = folder_path / 'art.svg.png'
        if not produced.exists():
            raise RuntimeError('QuickLook could not rasterize SVG artwork')
        shutil.copyfile(produced, out_path)


def render(name, view_box, element):
    svg = xml.Element(namespace + 'svg', viewBox=view_box)
    svg.append(source.find(namespace + 'defs'))
    svg.append(element)
    rasterize(xml.tostring(svg), resources / (name + '.png'), 630)


render('fish', '745 33 420 264', source.find('.//*[@class="fish"]'))
wave = xml.Element(namespace + 'path', d=source.find('.//*[@id="current"]').get('d'))
wave.attrib.update(stroke='#83e8d0', opacity='.28', fill='none')
wave.set('stroke-width', '3')
render('current', '400 146 840 220', wave)

iconset = Path('build/Caiyu.iconset')
iconset.mkdir(exist_ok=True)
icon = Path('images/cy-c-tide-v1.png')
rasterize(Path('images/MenuFish.svg').read_bytes(), resources / 'MenuFish.png', 36)
for size in (16, 32, 128, 256, 512):
    for factor in (1, 2):
        suffix = '@2x' if factor == 2 else ''
        output = iconset / f'icon_{size}x{size}{suffix}.png'
        subprocess.run(['sips', '-Z', str(size * factor), icon, '--out', output], check=True, stdout=subprocess.DEVNULL)
subprocess.run(['iconutil', '-c', 'icns', iconset, '-o', resources / 'Caiyu.icns'], check=True)
