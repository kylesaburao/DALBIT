from kit import *
import math
R = '<div class="rule"></div>'

# ---------- TILE 1 HERO ----------
def menu_panel_hero():
    rows = (item_row('meat', 'SAMGYEOPSAL', 'PORK BELLY', counter(2)) +
            item_row('meat', 'HANWOO GALBI', 'KOREAN BEEF SHORT RIB', counter(0)) +
            item_row('meat', 'CHADOLBAEGI', 'THIN-SLICED BRISKET', counter(0)))
    return (f'<div class="glass panel" style="position: absolute; right: 96px; top: 50%; transform: translateY(-50%); width: 440px">'
            f'{menu_title()}{cats("GRILL")}{R}'
            f'<div class="col" style="gap:8px">{rows}</div>{R}'
            f'{order_bar()}{order_buttons()}</div>')

hero = f'''<img class="scene blur" src="{SCENE}" alt="">
<div style="position: absolute; inset: 0; background: rgba(11,12,13,.18)"></div>
<div class="glass pill full" style="position: absolute; top: 60px; left: 50%; transform: translateX(-50%)">{ico("moon","ico s")}<span>+20 MOON MEAL</span></div>
{menu_panel_hero()}
<div style="position: absolute; right: 16px; top: 50%; transform: translateY(-50%)">{disc_column()}</div>
<p class="note" style="position: absolute; left: 22px; bottom: 18px">TABLE 12 | SEAT 3 | MENU OPEN FROM THE TABLE TABLET</p>'''
page('Main.dc.html', 'Hero: menu open in game', 1360, 765, 'HERO', hero)

# ---------- TILE 2 RIGHT-EDGE COLUMN ----------
def lettered(letter, inner):
    return (f'<div class="col" style="gap: 16px; align-items: flex-end">'
            f'<span class="h half" style="width: 64px; text-align: center">{letter}</span>'
            f'<div style="height: 464px; display: flex; flex-direction: column; justify-content: center">{inner}</div></div>')
col = f'''<div style="position: absolute; left: 16px; right: 16px; top: 56px; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); justify-items: end; padding-right: 40px">
{lettered("A", disc_column(lit="SETTINGS"))}
{lettered("B", disc_column(skip=("STAFF",), pulse="pulse"))}
{lettered("C", disc_column(hover="EMOTE"))}
</div>
<div class="col" style="position: absolute; left: 16px; right: 16px; bottom: 24px; gap: 8px; align-items: center">
<span class="note">A | ALL SIX, SETTINGS OPEN AND LIT</span>
<span class="note">B | NON-STAFF, FIVE RE-CENTRED, MOON PULSING</span>
<span class="note">C | LABELS STAY HIDDEN, ONE SHOWS ONLY ON HOVER</span>
<span class="note" style="margin-top: 8px">ONE PANEL OPEN AT A TIME | NO CLOSE BUTTONS</span>
<span class="note">THE DISC TOGGLES ITS PANEL</span>
</div>'''
page('Column.dc.html', 'Right-edge disc column states', 560, 765, 'RIGHT-EDGE COLUMN', col)

# ---------- TILE 3 SETTINGS ----------
settings = f'''<div class="stage" style="gap: 16px">
<div class="glass panel" style="width: 240px">
<span class="h full">SETTINGS</span>
{slider("MUSIC", 80)}
{slider("AMBIENCE", 100)}
{slider("EFFECTS", 60)}
{R}
<div class="sb"><span class="h half">REDUCE MOTION</span><button type="button" class="switch" aria-label="Reduce motion" aria-pressed="false"></button></div>
</div>
{disc_column(lit="SETTINGS")}
</div>'''
page('Settings.dc.html', 'Settings panel', 680, 765, 'SETTINGS', settings)

# ---------- TILE 4 STAFF ----------
def sec(head, state, body, state_full=False):
    sc = 'full' if state_full else 'half'
    st = f'<span class="h {sc}">{state}</span>' if state else ''
    return f'<div class="col" style="gap:8px"><div class="sb"><span class="h full">{head}</span>{st}</div>{body}</div>'

def grid(n, chips):
    return f'<div class="g{n}">{chips}</div>'

def listbox(prefix, total, sel, first=1, rows=3, sel_note=''):
    """A fixed-height scrolling list: works for 3 options or 30. Shows `rows` options from `first`."""
    opts = []
    for i in range(first, min(first + rows, total + 1)):
        on = i == sel
        note = f'<span>{sel_note}</span>' if on and sel_note else ''
        opts.append(f'<button type="button" role="option" aria-selected="{"true" if on else "false"}" class="opt{" on" if on else ""}">'
                    f'<span class="row" style="gap:16px"><span class="num">{i:02d}</span><span>{prefix} {i}</span></span>{note}</button>')
    h = rows * 32 + (rows - 1) * 4 + 8 + 4
    thumb_h = max(12, 100 * rows / total)
    thumb_top = (100 - thumb_h) * (first - 1) / max(1, total - rows)
    return (f'<div class="listbox" role="listbox" style="height:{h}px">{"".join(opts)}'
            f'<span class="lbar" aria-hidden="true"><i style="top:{thumb_top:.1f}%;height:{thumb_h:.1f}%"></i></span></div>')

def music(name, playing, total, paused=False, first=1):
    ctl = chip('SKIP', 'act w') + (chip('RESUME', 'on act w') if paused else chip('PAUSE', 'act w'))
    state = 'PAUSED' if paused else f'TRACK {playing}'
    return sec(name, state, grid(2, ctl) + listbox('TRACK', total, playing, first, sel_note='PAUSED' if paused else 'PLAYING'), state_full=paused)

staff_sections = [
    sec('TIME', 'GOLDEN', tabs(['SUNRISE', 'NOON', 'GOLDEN', 'SUNSET', 'BLUE', 'NIGHT', 'CYCLE'], 'GOLDEN', cols=3)),
    sec('RAIN', 'AUTO', tabs(['ON', 'OFF', 'AUTO'], 'AUTO')),
    sec('DRONES', 'LIVE', chip('STOP', 'act w')),
    music('MUSIC HALL', 2, 6),
    music('MUSIC HWA', 1, 9),
    music('MUSIC ECLIPSE', 14, 20, paused=True, first=12),
    sec('CROWD', 'BUSY', tabs(['LOW', 'NORMAL', 'BUSY', 'EVENT'], 'BUSY')),
    sec('BANNER', 'SHOWING', f'<span class="field" style="flex:none">DOORS AT NINE, ECLIPSE OPENS</span>{chip("SEND", "act w")}'),
    sec('VISIT', 'ACT 2', chip('RANDOM', 'act w') + listbox('ACT', 12, 2, sel_note='ON STAGE')),
    sec('TELEPORT', '', grid(2, ''.join(chip(t, 'act w') for t in ['G STREET', '150 LOWER', '151 MOONLIGHT', '181 SKY GARDEN']))),
]
staff = f'''<div class="glass panel" style="position: absolute; left: 30px; top: 64px; width: 460px; padding-right: 28px">
<span class="h full">STAFF</span>
{R}
{R.join(staff_sections)}
<div style="position: absolute; right: 8px; top: 20px; bottom: 20px; width: 2px; border-radius: 1px; background: rgba(222,228,236,.1)"><div style="position: absolute; left: 0; right: 0; top: 0; height: 64%; border-radius: 1px; background: rgba(222,228,236,.5)"></div></div>
</div>'''
page('Staff.dc.html', 'Staff sky panel', 520, 1725, 'STAFF', staff)

# ---------- TILE 5 DANCE ----------
INK = 'background: #121212; border: 2px solid rgba(255,255,255,.22); border-radius: 12px'
def dtabs(sel):
    return tabs(['CLUB', 'HARD', 'MORE'], sel, on='vio')
def dchip(label, cls=''):
    return chip(label, cls + ' w ink')
def shop(name, price):
    return (f'<button type="button" class="chip w ink na" disabled style="grid-column: 1 / -1; gap: 12px">'
            f'<span>{name}</span><span class="row" style="gap:6px">{ico("lock","ico s")}MOON {price}</span></button>')

club = (dchip('JACKING') + dchip('CUTTING SHAPES', 'vfill') + dchip('BERLIN SWAY') + dchip('LIQUID') +
        shop('TUTTING MOON', '300') + shop('ECLIPSE SPIN', '450'))
dance_main = f'''<div class="panel" style="{INK}; width: 400px; padding-right: 28px">
{dtabs("CLUB")}
<div class="sb">{chip("RANDOM", "ink act rowact")}<div class="row" style="gap:16px"><span class="h full">GLOWSTICKS</span><button type="button" class="switch vio" aria-label="Glowsticks" aria-pressed="true"></button></div></div>
{slider("SPEED", 33.3, "1X", notches=[0,16.67,33.3,50,66.7,83.3,100], labels=[("0.5X",0),("1X",33.3),("1.5X",66.7),("2X",100)])}
{slider("SHAKE", 40)}
<div style="height:1px;background:rgba(255,255,255,.18)"></div>
<div style="position: relative"><div class="g2">{club}</div>
<div style="position: absolute; right: -18px; top: 0; bottom: 0; width: 2px; background: rgba(255,255,255,.08); border-radius: 1px"><div style="position:absolute;left:0;right:0;top:0;height:60%;background:rgba(255,255,255,.45);border-radius:1px"></div></div></div>
</div>'''
hard = ''.join(dchip(n) for n in ['HAKKEN', 'JUMPSTYLE', 'JUMPSTYLE PAIR', 'RUNNING MAN', 'T-STEP', 'STOMP'])
more = ''.join(dchip(n) for n in ['BOUNCE', 'TWO-STEP', 'ARM SWAY', 'FIST PUMP', 'SHUFFLE', 'JUMP', 'SPIN', 'HANDS-UP WAVE', 'CLASSIC 1', 'CLASSIC 2', 'CLASSIC 3'])
dance = f'''<div class="stage" style="gap: 48px; align-items: center">
<div class="row" style="gap: 16px; align-items: center">{dance_main}{ditem("note", "DANCE", "vio")}</div>
<div class="col" style="gap: 8px; width: 400px">
<span class="note">HARD TAB</span>
<div class="panel" style="{INK}; padding-right: 28px">{dtabs("HARD")}<div class="g2">{hard}</div></div>
<span class="note" style="margin-top: 8px">MORE TAB</span>
<div class="panel" style="{INK}; padding-right: 28px">{dtabs("MORE")}<div class="g2">{more}</div></div>
</div>
</div>'''
page('Dance.dc.html', 'Dance panel', 1080, 840, 'DANCE', dance)

# ---------- TILE 6 EMOTE ----------
def wheel(size, hub, hub_label, hub_sub, r, slot, slots):
    c = size / 2
    parts = []
    for k in range(8):
        ang = 22.5 + 45 * k
        parts.append(f'<div style="position:absolute;left:{c}px;top:{c}px;width:{c - hub/2 - 4}px;height:1px;background:rgba(222,228,236,.14);transform-origin:0 0;transform:rotate({ang}deg) translateX({hub/2 + 2}px)"></div>')
    for k, s in enumerate(slots):
        th = math.radians(-90 + 45 * k)
        x = c + r * math.cos(th) - slot / 2
        y = c + r * math.sin(th) - slot / 2
        pos = f'position:absolute;left:{x:.1f}px;top:{y:.1f}px;width:{slot}px;height:{slot}px;border-radius:50%'
        if s is None:
            parts.append(f'<div style="{pos};border:2px dashed rgba(222,228,236,.18)" aria-hidden="true"></div>')
        else:
            icon, label, cls = s
            parts.append(f'<button type="button" class="chip {cls}" style="{pos};padding:0;flex-direction:column;gap:6px" aria-label="{label.title() or icon.title()}"{" disabled" if "na" in cls else ""}>{ico(icon, "ico m" if slot > 70 else "ico s")}{f'<span class="h" style="letter-spacing:.08em">{label}</span>' if label else ''}</button>')
    hubel = (f'<div style="position:absolute;left:{c-hub/2}px;top:{c-hub/2}px;width:{hub}px;height:{hub}px;border-radius:50%;border:2px solid rgba(222,228,236,.3);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;background:rgba(11,12,13,.5)">'
             f'<span class="h full">{hub_label}</span><span class="h half">{hub_sub}</span></div>')
    return f'<div class="glass" style="position:relative;width:{size}px;height:{size}px;border-radius:50%">{"".join(parts)}{hubel}</div>'

big = wheel(400, 124, 'GESTURES', '1 / 2', 134, 80, [
    ('toast', 'TOAST', 'on'), ('bow', 'BOW', ''), ('wave', 'WAVE', ''), ('point', 'POINT', ''),
    ('cheer', 'CHEER', ''), ('laugh', 'LAUGH', ''), None, None])
small = wheel(320, 96, 'MOON', '2 / 2', 116, 72, [
    ('heart', 'HEART', ''), ('sparkle', 'SHINE', ''), ('lock', '200', 'na'), ('lock', '300', 'na'),
    ('lock', '450', 'na'), None, None, None])
emote = f'''<div style="position: absolute; left: 80px; top: 64px">{big}</div>
<div class="row" style="position: absolute; left: 16px; top: 488px; gap: 24px; align-items: center">{small}
<div class="col" style="gap: 8px"><span class="h full">MOON PAGE</span><span class="note">BOUGHT EMOTES</span><span class="note">LOCKED ONES</span><span class="note">SHOW THEIR PRICE</span><span class="note">Q E TURNS THE PAGE</span></div></div>'''
page('Emote.dc.html', 'Emote wheel', 560, 840, 'EMOTE', emote)

# ---------- TILE 7 MOON SHOP / OWNED ----------
def srow(icon, name, right, extra=''):
    return (f'<div class="sb" style="min-height:36px;gap:16px"><div class="col" style="gap:4px;min-width:0"><span class="t full">{name}</span>{extra}</div>{right}</div>')
def price(p, cls=''): return act(f'MOON {p}', cls)
def recipient(name):
    return f'<div class="sb" style="min-height:36px;gap:16px"><span class="t full">{name}</span>{act("SEND")}</div>'

expanded = f'''<div class="hirow col" style="gap: 8px">
{srow("chopsticks", "RED LACQUER", price(150, "on"))}
{R}
<div class="sb" style="min-height:36px;gap:16px"><span class="t half">FOR YOU</span>{act("BUY")}</div>
<div class="sb" style="min-height:36px;gap:16px"><span class="t half">FOR SOMEONE HERE</span>{act("GIFT", "on")}</div>
{R}
<span class="h half">GIFT TO</span>
{recipient("MINJI")}{recipient("HARU")}
</div>'''
shop_panel = f'''<div class="glass panel" style="width: 384px">
{moon_header("SHOP")}
<div class="col" style="gap: 8px">
<span class="h half">CHOPSTICKS</span>
{srow("chopsticks", "LACQUER CHOPSTICKS", price(150))}
{expanded}
{srow("chopsticks", "BANGJJA BRASS SET", price(200))}
{srow("chopsticks", "TITANIUM 2100", price(300))}
</div>
<div class="col" style="gap: 8px">
<span class="h half">CUP</span>
{srow("cup", "BRASS SOJU CUP", price(150))}
{srow("cup", "ONGGI SHOT CUP", '<span class="h half" style="width:120px;text-align:center;flex:none">OWNED</span>')}
</div>
</div>'''
ribbon = '<span class="tag">GIFT FROM MINJI</span>'
owned_panel = f'''<div class="glass panel" style="width: 384px">
{moon_header("OWNED")}
<div class="col" style="gap: 8px">
<span class="h half">CHOPSTICKS</span>
{srow("chopsticks", "LACQUER CHOPSTICKS", act("EQUIP"))}
{srow("chopsticks", "RED LACQUER", act("EQUIP"), ribbon)}
</div>
<div class="col" style="gap: 8px">
<span class="h half">CUP</span>
{srow("cup", "ONGGI SHOT CUP", act("WORN", "on"))}
</div>
</div>'''
empty1 = '''<div class="glass panel" style="width: 384px"><span class="h half">GIFT TO</span><span class="t half">NO ONE ELSE HERE</span></div>'''
empty2 = '''<div class="glass panel" style="width: 384px"><span class="h half">OWNED</span><span class="t half">NOTHING YET</span></div>'''
moonshop = f'''<div class="row" style="position: absolute; left: 84px; top: 60px; gap: 24px; align-items: flex-start">
{shop_panel}
<div class="col" style="gap: 12px">{owned_panel}<span class="note" style="margin-top: 12px">GIFT TO | EMPTY STATE</span>{empty1}<span class="note" style="margin-top: 12px">OWNED | EMPTY STATE</span>{empty2}</div>
</div>'''
page('MoonShop.dc.html', 'Moon panel shop and owned', 960, 840, 'MOON SHOP', moonshop)
print('band a ok')
