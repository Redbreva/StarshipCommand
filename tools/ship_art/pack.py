"""Puts the pictures where the game loads them: usage pack.py <pictures> <Resources>"""
import sys,os
from PIL import Image
A,R=sys.argv[1:3]; os.makedirs(R,exist_ok=True); S=184
def save(im,name): im.save(f'{R}/{name}.png',optimize=True); print(name,im.size,os.path.getsize(f'{R}/{name}.png')//1024,'KB')
for n in [f'ship_{i}' for i in range(11)]+['ship_title']: save(Image.open(f'{A}/{n}.png').convert('RGBA'),n)
for i,n in enumerate(['Raider','Cloaker','Viper','Stalker','Corsair','Dreadnought']):
    im=Image.new('RGBA',(8*S,8*S)); [im.paste(Image.open(f'{A}/turns/{n}_{k:02}.png').convert('RGBA'),(k%8*S,k//8*S)) for k in range(64)]; save(im,f'attacker_{i}')
Image.open(f'{A}/planet_land.png').convert('RGB').save(f'{R}/planet_land.jpg',quality=93); save(Image.open(f'{A}/planet_masks.png').convert('RGB'),'planet_masks')
