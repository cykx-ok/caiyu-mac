import subprocess
import sys
import xml.etree.ElementTree as xml
from pathlib import Path

resources = Path(sys.argv[1])
source = xml.parse('docs/caiyu/banner.svg')
namespace = '{http://www.w3.org/2000/svg}'


def render(name, view_box, element):
    svg = xml.Element(namespace + 'svg', viewBox=view_box)
    svg.append(source.find(namespace + 'defs'))
    svg.append(element)
    subprocess.run(['rsvg-convert', '-w', '630', '-o', resources / (name + '.png')],
                   input=xml.tostring(svg), check=True)


render('fish', '745 33 420 264', source.find('.//*[@class="fish"]'))
wave = xml.Element(namespace + 'path', d=source.find('.//*[@id="current"]').get('d'))
wave.attrib.update(stroke='#83e8d0', opacity='.28', fill='none')
wave.set('stroke-width', '3')
render('current', '400 146 840 220', wave)

iconset = Path('build/Caiyu.iconset')
iconset.mkdir(exist_ok=True)
icon = xml.Element(namespace + 'svg', viewBox='700 -80 500 500')
icon.append(source.find(namespace + 'defs'))
xml.SubElement(icon, namespace + 'rect', x='742', y='-38', width='416', height='416', rx='94', fill='url(#sky)')
icon.append(source.find('.//*[@class="fish"]'))
for size in (16, 32, 128, 256, 512):
    for factor in (1, 2):
        suffix = '@2x' if factor == 2 else ''
        output = iconset / f'icon_{size}x{size}{suffix}.png'
        subprocess.run(['rsvg-convert', '-w', str(size * factor), '-o', output], input=xml.tostring(icon), check=True)
subprocess.run(['iconutil', '-c', 'icns', iconset, '-o', resources / 'Caiyu.icns'], check=True)
