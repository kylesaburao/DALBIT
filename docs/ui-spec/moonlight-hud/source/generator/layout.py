import json, os, re
from kit import PROJ
G, GR = 80, 120
bands = [
    ['Main.dc.html', 'Column.dc.html', 'Settings.dc.html'],
    ['Dance.dc.html', 'Emote.dc.html', 'MoonShop.dc.html'],
    ['MoonInfo.dc.html', 'Menu.dc.html', 'Orders.dc.html'],
    ['Send.dc.html', 'Tablet.dc.html'],
    ['Party.dc.html', 'Lift.dc.html', 'Photo.dc.html'],
    ['Banner.dc.html', 'Tipsy.dc.html', 'Loading.dc.html'],
]
TITLES = {'Main.dc.html': 'HERO', 'Column.dc.html': 'RIGHT-EDGE COLUMN', 'Settings.dc.html': 'SETTINGS', 'Staff.dc.html': 'STAFF',
          'Dance.dc.html': 'DANCE', 'Emote.dc.html': 'EMOTE', 'MoonShop.dc.html': 'MOON SHOP', 'MoonInfo.dc.html': 'MOON ALBUM STATS EVENTS',
          'Menu.dc.html': 'MENU', 'Orders.dc.html': 'YOUR ORDERS', 'Send.dc.html': 'SEND', 'Tablet.dc.html': 'TABLET AND PLACE',
          'Party.dc.html': 'PARTY AND DESK', 'Lift.dc.html': 'LIFT', 'Photo.dc.html': 'PHOTO', 'Banner.dc.html': 'BANNER AND TOAST',
          'Tipsy.dc.html': 'TIPSY EDGE', 'Loading.dc.html': 'LOADING'}
def size(f):
    m = re.search(r'"\$preview":\{"width":(\d+),"height":(\d+)\}', open(os.path.join(PROJ, f)).read())
    return int(m.group(1)), int(m.group(2))
boards, order = {}, []
y = 0
for i, band in enumerate(bands):
    x, hmax = 0, 0
    for f in band:
        w, h = size(f)
        boards[f] = {'x': x, 'y': y, 'w': w, 'h': h, 'title': TITLES[f], 'radius': 16}
        order.append(f)
        x += w + G
        hmax = max(hmax, h)
    if i == 0:
        w, h = size('Staff.dc.html')
        boards['Staff.dc.html'] = {'x': x, 'y': 0, 'w': w, 'h': h, 'title': 'STAFF', 'radius': 16}
        order.append('Staff.dc.html')
        print('band 1 width incl staff', x + w)
    print('band', i + 1, 'width', x - G, 'height', hmax)
    y += hmax + GR
    if i == 1:
        y = max(y, boards['Staff.dc.html']['h'] + GR)
p = os.path.join(PROJ, 'canvas.json')
idx = json.load(open(p))
idx['title'] = '달빛 MOONLIGHT HUD'
idx['boards'] = boards
idx['order'] = order
idx['notes']['title']['text'] = '달빛 MOONLIGHT HUD'
json.dump(idx, open(p, 'w'), ensure_ascii=False, indent=1)
