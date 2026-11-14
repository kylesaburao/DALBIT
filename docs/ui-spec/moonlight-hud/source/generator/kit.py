import os, json
ROOT = '/mnt/user-data/outputs/artifacts/5d0120a2-1461-492e-864d-7cffeb0ab38b'
PROJ = os.path.join(ROOT, 'project')
os.makedirs(PROJ, exist_ok=True)
CSS = '/_blob/13278470046836b8b5536794bd0aae50'
SCENE = '/_blob/2d9046cc4cee50649ae8d73ed1957d1a'
CAB = '/_blob/79a97312d846945bff54c727d1df1e0c'
FONTS = 'https://fonts.googleapis.com/css2?family=Montserrat:wght@500;600&amp;family=Noto+Sans+KR:wght@500;700&amp;display=swap'

ICONS = {
 'gear': '<circle cx="12" cy="12" r="5.6"/><circle cx="12" cy="12" r="2.2"/>' + ''.join(
     f'<rect x="10.4" y="2.6" width="3.2" height="3" rx=".5" transform="rotate({k*60} 12 12)"/>' for k in range(6)),
 'badge': '<rect x="5.5" y="4" width="13" height="16.5" rx="2.5"/><path d="M10 4V2.8h4V4"/><circle cx="12" cy="10.2" r="2.3"/><path d="M8.6 16.2c.8-1.7 2-2.4 3.4-2.4s2.6.7 3.4 2.4"/>',
 'note': '<circle cx="12" cy="12" r="9.2"/><path d="M10.6 15.6V8.2l5-1.4v7.4"/><circle cx="9.2" cy="15.6" r="1.5"/><circle cx="14.2" cy="14.2" r="1.5"/>',
 'wave': '<path d="M8 13.5V7.6a1.25 1.25 0 0 1 2.5 0V12"/><path d="M10.5 11.2V5.6a1.25 1.25 0 0 1 2.5 0v5.6"/><path d="M13 11.2V6.6a1.25 1.25 0 0 1 2.5 0V12"/><path d="M15.5 12V9.2a1.25 1.25 0 0 1 2.5 0v5a6 6 0 0 1-6 6h-.8a5 5 0 0 1-4.1-2.2l-2.4-3.6a1.3 1.3 0 0 1 2-1.6L8 14.2"/><path d="M19.4 4.6c.9.7 1.5 1.7 1.7 2.8"/><path d="M3.4 7c.2-1.1.9-2.1 1.8-2.7"/>',
 'moon': '<path d="M19.5 14.6A8 8 0 1 1 9.4 4.5a6.4 6.4 0 0 0 10.1 10.1z"/>',
 'camera': '<rect x="3" y="7" width="18" height="12.5" rx="2.5"/><path d="M8.5 7l1.4-2.4h4.2L15.5 7"/><circle cx="12" cy="13.2" r="3.4"/>',
 'minus': '<path d="M6.5 12h11"/>',
 'plus': '<path d="M6.5 12h11M12 6.5v11"/>',
 'meat': '<path d="M3.8 15.2c1.8-5.8 7-9 13.6-8.3 2.2.2 2.9 2 1.9 3.6-2.4 4.2-8 7.6-13 7.6-1.8 0-2.9-1.2-2.5-2.9z"/><path d="M7 14.6c3-.6 6-2.4 8.6-5"/>',
 'bottle': '<path d="M10 3h4"/><path d="M10.6 3v3.6l-2.1 3v9.6a1.6 1.6 0 0 0 1.6 1.6h3.8a1.6 1.6 0 0 0 1.6-1.6V9.6l-2.1-3V3"/><path d="M8.5 13.2h7"/>',
 'glass': '<path d="M7 4h10l-1.3 15a1.6 1.6 0 0 1-1.6 1.5H9.9a1.6 1.6 0 0 1-1.6-1.5L7 4z"/><path d="M7.6 10h8.8"/>',
 'bowl': '<path d="M3.5 11.5h17a8.5 8.5 0 0 1-17 0z"/><path d="M8.5 8c0-1.2 1-1.6 1-2.8M12 8c0-1.2 1-1.6 1-2.8M15.5 8c0-1.2 1-1.6 1-2.8"/>',
 'cloche': '<path d="M4 16.5h16"/><path d="M5.5 16.5a6.5 6.5 0 0 1 13 0"/><path d="M12 8V6.5"/><path d="M3 19.5h18"/>',
 'bingsu': '<path d="M6 12.5h12l-1.5 7a1.6 1.6 0 0 1-1.6 1.3H9.1a1.6 1.6 0 0 1-1.6-1.3L6 12.5z"/><path d="M6.6 12.5a5.4 5.4 0 0 1 10.8 0"/><path d="M12 7.1V5"/>',
 'star': '<path d="M12 3.6l2.6 5.2 5.7.8-4.1 4 1 5.7L12 16.6l-5.2 2.7 1-5.7-4.1-4 5.7-.8z"/>',
 'check': '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
 'lock': '<rect x="5.5" y="10.5" width="13" height="9.5" rx="2"/><path d="M8.5 10.5V8a3.5 3.5 0 0 1 7 0v2.5"/>',
 'toast': '<path d="M4.5 4h5l-.4 5.6a2.1 2.1 0 0 1-4.2 0z"/><path d="M7 11.8V19M5 19h4"/><path d="M14.5 4h5l-.4 5.6a2.1 2.1 0 0 1-4.2 0z"/><path d="M17 11.8V19M15 19h4"/><path d="M12 2.5v1.8M10.4 3.3l.6.8M13.6 3.3l-.6.8"/>',
 'bow': '<circle cx="7.2" cy="7.4" r="2.2"/><path d="M9.4 9.2l6.4 3.4V20.5"/><path d="M12.4 10.8l-.9 5"/><path d="M15.8 15.5l-3 5"/>',
 'point': '<path d="M9 21v-6l-2.2-2.3a1.4 1.4 0 0 1 2-2l1.7 1.6V4.8a1.25 1.25 0 0 1 2.5 0v6.4"/><path d="M13 10.4V9.6a1.2 1.2 0 0 1 2.4 0v1.8"/><path d="M15.4 11.4v-.6a1.2 1.2 0 0 1 2.4 0v3.8a6 6 0 0 1-5.8 6.4H9"/>',
 'cheer': '<circle cx="12" cy="5" r="2"/><path d="M12 8.2v6.6M12 14.8l-3 5.4M12 14.8l3 5.4M12 10.4L6.8 6.4M12 10.4l5.2-4"/>',
 'laugh': '<circle cx="12" cy="12" r="9"/><path d="M8 10c.6-.8 1.6-.8 2.2 0M13.8 10c.6-.8 1.6-.8 2.2 0"/><path d="M7.6 13.6h8.8a4.4 4.4 0 0 1-8.8 0z"/>',
 'heart': '<path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/>',
 'sparkle': '<path d="M12 3.5l1.8 6.7 6.7 1.8-6.7 1.8L12 20.5l-1.8-6.7L3.5 12l6.7-1.8z"/>',
 'chopsticks': '<path d="M5.5 21L16 3M10 21.5L19.5 4"/>',
 'cup': '<path d="M6.5 8h11l-1.4 10.4a2 2 0 0 1-2 1.7h-4.2a2 2 0 0 1-2-1.7z"/><path d="M7 12h10"/>',
 'gift': '<rect x="4" y="9" width="16" height="4" rx="1"/><rect x="5.5" y="13" width="13" height="7.5" rx="1"/><path d="M12 9v11.5"/><path d="M12 9c-1.4-3-5-3.6-5-1.6S10 9 12 9zM12 9c1.4-3 5-3.6 5-1.6S14 9 12 9z"/>',
 'dooropen': '<path d="M12 4.5v15"/><path d="M8 8.5L4.5 12 8 15.5"/><path d="M16 8.5l3.5 3.5-3.5 3.5"/>',
 'doorclose': '<path d="M12 4.5v15"/><path d="M4.5 8.5L8 12l-3.5 3.5"/><path d="M19.5 8.5L16 12l3.5 3.5"/>',
 'user': '<circle cx="12" cy="8.2" r="3.6"/><path d="M5 20a7 7 0 0 1 14 0"/>',
 'run': '<circle cx="15" cy="4.6" r="1.9"/><path d="M8 21l3-5.4 3 2.4v3"/><path d="M6.5 11.6l3.2-3.4h4.2l2.4 3 3.1.6"/><path d="M11 15.6l2.6-7.4"/>',
 'jump': '<path d="M12 18V5.5M7 10.5l5-5 5 5"/><path d="M6 20.5h12"/>',
 'door': '<path d="M6.5 21V3.5h11V21"/><path d="M4 21h16"/><path d="M14.4 12.2h.01"/>',
 'table': '<ellipse cx="12" cy="10" rx="8.5" ry="3.5"/><path d="M5 12v7M19 12v7M12 13.5v6"/>',
 'seat': '<path d="M7 3.5v9h10"/><path d="M7 12.5v8M17 12.5v8"/><path d="M7 7.5h3"/>',
 'pin': '<path d="M12 21s-6.5-5.6-6.5-11a6.5 6.5 0 0 1 13 0c0 5.4-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.4"/>',
 'shuffle': '<path d="M4 7h3.5c4 0 5 10 9 10H20M17.5 14.5L20 17l-2.5 2.5"/><path d="M4 17h3.5c1.4 0 2.4-1.2 3.2-2.8M13.3 9.8C14.1 8.2 15.1 7 16.5 7H20M17.5 4.5L20 7l-2.5 2.5"/>',
 'glow': '<path d="M7 19.5L15.5 4.5"/><path d="M11 20.5l6.5-11.5"/><path d="M18.5 3.2l.5 1.4 1.4.5-1.4.5-.5 1.4-.5-1.4-1.4-.5 1.4-.5z"/>',
 'warn': '<path d="M10.3 4.4a2 2 0 0 1 3.4 0l7.4 12.9A2 2 0 0 1 19.4 20.3H4.6a2 2 0 0 1-1.7-3L10.3 4.4z"/><path d="M12 9.5v4.2"/><path d="M12 16.9h.01"/>',
 'eye': '<path d="M2.8 12S6.2 5.8 12 5.8 21.2 12 21.2 12 17.8 18.2 12 18.2 2.8 12 2.8 12z"/><circle cx="12" cy="12" r="2.8"/>',
 'queue': '<circle cx="5" cy="9" r="2.4"/><circle cx="12" cy="9" r="2.4"/><circle cx="19" cy="9" r="2.4"/><path d="M1.5 18a3.5 3.5 0 0 1 7 0"/><path d="M8.5 18a3.5 3.5 0 0 1 7 0"/><path d="M15.5 18a3.5 3.5 0 0 1 7 0"/>',
 'cross': '<path d="M6 6l12 12M18 6L6 18"/>',
 'info': '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.01"/>',
 'deck': '<rect x="3" y="4" width="18" height="16" rx="2.5"/><circle cx="10" cy="12" r="4.6"/><path d="M10 12h.01"/><circle cx="17.5" cy="7.5" r="1.5"/><path d="M17.5 9v4.6l-4.3 1.2"/>',
}

def ico(name, cls='ico'):
    return f'<svg class="{cls}" viewBox="0 0 24 24" aria-hidden="true">{ICONS[name]}</svg>'

def chip(label, cls='', aria=None, disabled=False, style=''):
    a = f' aria-label="{aria}"' if aria else ''
    d = ' disabled' if disabled or 'na' in cls.split() else ''
    st = f' style="{style}"' if style else ''
    return f'<button type="button" class="chip {cls}"{a}{d}{st}>{label}</button>'

def ichip(icon, aria, cls='sq', icls='ico s'):
    return chip(ico(icon, icls), cls, aria=aria)

def disc(icon, label, cls=''):
    return f'<button type="button" class="disc {cls}" aria-label="{label.title()}">{ico(icon)}</button>'

CURSOR = ('<svg viewBox="0 0 24 24" aria-hidden="true" style="position:absolute;left:38px;top:36px;width:22px;height:22px;pointer-events:none">'
          '<path d="M5 3.5l13 7.2-5.8 1.3-2.6 5.5z" fill="#DEE4EC" stroke="#0B0C0D" stroke-width="1.4" stroke-linejoin="round"/></svg>')

def ditem(icon, label, cls='', hover=False):
    h = ' hover' if hover else ''
    cur = CURSOR if hover else ''
    return f'<div class="ditem{h}"><span class="dlab">{label}</span>{disc(icon, label, cls)}{cur}</div>'

DISCS = [('camera', 'PHOTO'), ('moon', 'MOON'), ('wave', 'EMOTE'), ('note', 'DANCE'), ('badge', 'STAFF'), ('gear', 'SETTINGS')]

def disc_column(lit=None, skip=(), pulse='breathe', hover=None):
    out = []
    for icon, lab in DISCS:
        if lab in skip: continue
        cls = ''
        if lab == lit: cls = 'on'
        if lab == 'MOON': cls = (cls + ' ' + pulse).strip()
        out.append(ditem(icon, lab, cls, hover=(lab == hover)))
    return '<div class="dcol">' + ''.join(out) + '</div>'

def counter(n, max_=10):
    on = ' on' if n > 0 else ''
    vc = 'full' if n > 0 else 'half'
    dis = '' if n > 0 else ' disabled'
    return (f'<div class="stepper{on}" role="group" aria-label="Quantity">'
            f'<button type="button" class="stepbtn" aria-label="Remove one"{dis}>{ico("minus","ico s")}</button>'
            f'<span class="stepval {vc}">{n} / {max_}</span>'
            f'<button type="button" class="stepbtn" aria-label="Add one">{ico("plus","ico s")}</button></div>')

def act(label, cls=''):
    return chip(label, ('act rowact ' + cls).strip())

def item_row(icon, name, eng, right, tag=None, lit=False):
    t = f'<span class="tag">{tag}</span>' if tag else ''
    return (f'<div class="sb" style="min-height:44px;gap:16px"><div class="row grow" style="gap:8px">'
            f'<span class="half" style="width:24px;display:flex;flex:none">{ico(icon, "ico m")}</span>'
            f'<div class="col grow" style="gap:4px"><div class="row" style="gap:8px"><span class="t full">{name}</span>{t}</div>'
            f'<span class="sub half">{eng}</span></div></div>{right}</div>')

def tabs(labels, sel, cols=None, on='on', ghost=()):
    cols = cols or len(labels)
    multi = ' multi' if len(labels) > cols else ''
    out = []
    for l in labels:
        c = on if l == sel else ('ghost' if l in ghost else '')
        icon = ico('moon', 'ico s') if l in ghost else ''
        out.append(f'<button type="button" role="tab" aria-selected="{"true" if l == sel else "false"}" class="tab {c}">{icon}{l}</button>')
    return f'<div class="tabs{multi}" role="tablist" style="grid-template-columns: repeat({cols}, minmax(0, 1fr))">{"".join(out)}</div>'

CATS = ['GRILL', 'SETS', 'PLATES', 'DRINKS', 'DESSERTS', 'SIGNATURE']
def cats(lit, extra=False):
    return tabs(CATS + (['AFTER DARK'] if extra else []), lit, cols=3, ghost=('AFTER DARK',))

def menu_title(send_lit=False, title='MENU'):
    return (f'<div class="sb"><span class="h full">{title}</span><div class="row" style="gap:16px">'
            f'<span class="h half">TABLE 12 | SEAT 3</span>{act("SEND", "on" if send_lit else "")}</div></div>')

def mini_rail(frac):
    return (f'<div style="height:4px;border-radius:2px;background:rgba(222,228,236,.14);position:relative">'
            f'<div style="position:absolute;left:0;top:0;bottom:0;width:{frac*100:.1f}%;border-radius:2px;background:#DEE4EC"></div></div>')

def order_bar():
    return ('<div class="g2" style="gap:16px">'
            f'<div class="col" style="gap:8px"><div class="sb"><span class="h full">YOU</span><span class="h full">4 / 24</span></div>{mini_rail(4/24)}</div>'
            f'<div class="col" style="gap:8px"><div class="sb"><span class="h half">TABLE</span><span class="h half">9 / 144</span></div>{mini_rail(9/144)}</div>'
            '</div>')

def order_buttons(order='ORDER 3 ITEMS', order_cls='on', check_cls='', join_cls=''):
    return (f'<div class="col">{chip(order, order_cls + " act w")}'
            f'<div class="g2">{chip("CHECK", check_cls + " act w")}{chip("JOIN", join_cls + " act w")}</div></div>')

def moon_header(tab, saving=False):
    # Saving off is shown only as a small warning icon at the right of the header; nothing shows when saving is on.
    warn = '' if saving else (f'<span class="full" role="img" aria-label="Saving off" title="Saving off" style="display:flex">{ico("warn", "ico m")}</span>')
    return (f'<div class="sb"><div class="row" style="gap:16px;align-items:baseline">'
            f'<span class="h full">MOON</span><span class="big full">1,240</span></div>{warn}</div>'
            + tabs(['SHOP', 'OWNED', 'ALBUM', 'STATS', 'EVENTS'], tab))

def _at(p):
    return f'calc(10px + (100% - 20px) * {p/100:.4f})'

def slider(label, pct, value=None, notches=None, labels=None):
    value = value or f'{pct}%'
    n = ''
    if notches:
        n = ''.join(f'<span class="notch" style="left:{_at(p)}"></span>' for p in notches)
    lab = ''
    if labels:
        parts = []
        for k, (l, p) in enumerate(labels):
            if k == 0: pos = 'left:0'
            elif k == len(labels) - 1: pos = 'right:0'
            else: pos = f'left:{_at(p)};transform:translateX(-50%)'
            parts.append(f'<span class="h half" style="position:absolute;top:0;{pos};letter-spacing:.08em">{l}</span>')
        lab = '<div style="position:relative;height:16px">' + ''.join(parts) + '</div>'
    return (f'<div class="col" style="gap:8px"><div class="sb"><span class="h full">{label}</span><span class="h full">{value}</span></div>'
            f'<div class="rail" role="img" aria-label="{label.title()} {value}">{n}<div class="fill" style="width:{_at(pct)}"></div><span class="knob" style="left:{_at(pct)}"></span></div>{lab}</div>')

HEIGHTS = {'MoonShop.dc.html': 824, 'MoonInfo.dc.html': 872, 'Menu.dc.html': 684, 'Orders.dc.html': 1288, 'Send.dc.html': 560, 'Tablet.dc.html': 716, 'Party.dc.html': 648, 'Staff.dc.html': 1760}
def page(fname, title, w, h, caption, body, extra_style=''):
    h = HEIGHTS.get(fname, h)
    html = f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
<link rel="stylesheet" href="{CSS}">
</head>
<body>
<x-dc>
<helmet>
<link href="{FONTS}" rel="stylesheet">
<style>
body{{margin:0;background:#0B0C0D}}
</style>
</helmet>
<div class="dk tile" style="width: {w}px; height: {h}px{extra_style}">
{body}
<p class="cap">{caption}</p>
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":{w},"height":{h}}}}}'>
class Component extends DCLogic {{
renderVals() {{
return {{}};
}}
}}
</script>
</body>
</html>
'''
    open(os.path.join(PROJ, fname), 'w').write(html)
    return fname
