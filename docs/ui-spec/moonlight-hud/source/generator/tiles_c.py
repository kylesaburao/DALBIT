from kit import *
R = '<div class="rule"></div>'

def prompt(key, action, sub=None):
    s = f'<span class="sub half">{sub}</span>' if sub else ''
    return (f'<div class="glass row" style="display: inline-flex; align-self: flex-start; padding: 8px 16px 8px 8px; gap: 8px; border-radius: 999px">'
            f'<span class="key">{key}</span><div class="col" style="gap:4px"><span class="t full">{action}</span>{s}</div></div>')

# ---------- TILE 13 PARTY AND DESK ----------
def names(*ns):
    return '<div class="g3">' + ''.join(chip(ico('user', 'ico s') + n, 'act w') for n in ns) + '</div>'
marker = (f'<div class="col" style="align-items: center; gap: 0; width: max-content">'
          f'<div class="brassbox t full row" style="padding: 9px 16px; gap: 8px">{ico("table","ico s")}YOUR TABLE</div>'
          f'<svg width="14" height="9" viewBox="0 0 14 9" aria-hidden="true"><path d="M1 1l6 6 6-6" fill="none" stroke="#B59258" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/></svg></div>')
colA = f'''<div class="col" style="gap: 8px; width: 240px">
<span class="note">PROXIMITY PROMPT</span>{prompt("E", "TABLE FOR 4")}
<span class="note" style="margin-top: 16px">WORLD MARKER</span>{marker}
</div>'''
colB = f'''<div class="col" style="gap: 8px; width: 420px">
<span class="note">INVITE | BOTTOM CENTRE</span>
<div class="glass panel"><span class="h full">INVITE TO YOUR TABLE</span>{names("MINJI", "HARU", "JUNO")}{chip("CANCEL", "cancel act w")}</div>
<span class="note" style="margin-top: 16px">EMPTY STATE</span>
<div class="glass panel"><span class="h full">INVITE TO YOUR TABLE</span><span class="t half">NO ONE ELSE HERE</span>{chip("CANCEL", "cancel act w")}</div>
<span class="note" style="margin-top: 16px">INVITEE CARD</span>
<div class="glass panel"><span class="msg full">MINJI INVITES YOU TO TABLE 12</span><div class="g2">{chip("JOIN", "on act w")}{chip("NOT NOW", "cancel act w")}</div></div>
</div>'''
def room(name, status, ch, mine=False):
    c = 'full' if mine else 'half'
    return (f'<div class="sb" style="min-height:44px;gap:16px"><div class="row" style="gap:8px"><span class="{c}" style="display:flex;width:24px">{ico("door","ico m")}</span>'
            f'<div class="col" style="gap:4px"><span class="t full">{name}</span><span class="sub {c}">{status}</span></div></div>{ch}</div>')
rooms = f'''<div class="col" style="gap: 8px; width: 420px">
<span class="note">HOST DESK</span>
<div class="glass panel"><span class="h full">PRIVATE ROOMS</span>{R}
<div class="col" style="gap:8px">
{room("ROOM 1", "FREE", act("BOOK"))}
{room("ROOM 2", "BOOKED | YOU", act("RELEASE", "on"), mine=True)}
{room("ROOM 3", "BOOKED", act("BOOK", "na"))}
{room("ROOM 4", "FREE", act("BOOK"))}
</div></div></div>'''
party = f'<div style="position: absolute; left: 0; right: 0; top: 64px; display: flex; justify-content: center; align-items: flex-start; gap: 40px">{colA}{colB}{rooms}</div>'
page('Party.dc.html', 'Party HUD and host desk', 1240, 765, 'PARTY AND DESK', party)

# ---------- TILE 14 LIFT ----------
TRI = '<path d="M12 4.2L20.5 18.8H3.5z" fill="currentColor" stroke="currentColor" stroke-width="2.6" stroke-linejoin="round"/>'
arrow = (f'<div style="position: relative; width: 36px; height: 56px" role="img" aria-label="Going up">'
         f'<svg viewBox="0 0 24 24" style="position:absolute;left:0;top:28px;width:36px;height:36px;color:rgba(222,228,236,.12)" aria-hidden="true">{TRI}</svg>'
         f'<svg viewBox="0 0 24 24" style="position:absolute;left:0;top:16px;width:36px;height:36px;color:rgba(222,228,236,.3)" aria-hidden="true">{TRI}</svg>'
         f'<svg viewBox="0 0 24 24" style="position:absolute;left:0;top:2px;width:36px;height:36px;color:#DEE4EC" aria-hidden="true">{TRI}</svg></div>')
floors = ''.join(chip(f, ('on ' if f.startswith('151') else '') + 'act w') for f in ['181 SKY GARDEN', '151 MOONLIGHT', '150 LOWER', 'G STREET'])
def lift_panel(title):
    return (f'<div class="glass panel" style="width: 232px">{title}{R}<div class="col" style="gap: 8px">{floors}</div>{R}'
            f'<div class="row" style="gap: 16px; justify-content: center">{disc("dooropen", "Door open")}{disc("doorclose", "Door close")}</div></div>')
moving = f'<div class="row" style="gap: 16px; height: 56px"><span class="big full">151</span>{arrow}</div>'
loading_t = '<div class="row" style="height: 56px"><span class="full" style="font-size: 24px; letter-spacing: .08em">LOADING</span></div>'
lift = f'''<img class="scene blur" src="{CAB}" alt="">
<div style="position: absolute; inset: 0; background: rgba(11,12,13,.25)"></div>
<div class="row" style="position: absolute; left: 16px; top: 64px; gap: 24px; align-items: flex-start">
<div class="col" style="gap: 8px"><span class="note">IN MOTION</span>{lift_panel(moving)}</div>
<div class="col" style="gap: 8px"><span class="note">TITLE VARIANT</span>{lift_panel(loading_t)}</div>
</div>
<div class="col" style="position: absolute; left: 16px; bottom: 24px; gap: 8px">
<span class="note">CALLED FLOOR STAYS LIT</span>
<span class="note">ARROW GLIDES UP WITH A FADED TRAIL</span>
</div>'''
page('Lift.dc.html', 'Lift HUD', 600, 765, 'LIFT', lift)

# ---------- TILE 15 PHOTO ----------
F24 = 'font-size: 24px; letter-spacing: .08em'
def pchip(inner, cls='', aria=None, sq=False):
    st = 'height: 48px; width: 48px; padding: 0' if sq else f'height: 48px; padding: 0 20px; {F24}'
    return chip(inner, cls, aria=aria, style=st)
def stepper(label, value, vw):
    return (f'<div class="seg" role="group" aria-label="{label.title()}" style="padding-left: 20px">'
            f'<span class="full" style="{F24}; margin-right: 8px">{label}</span>'
            f'{pchip(ico("minus"), aria="Less " + label.lower(), sq=True)}'
            f'<span class="full" style="{F24}; width: {vw}px; text-align: center">{value}</span>'
            f'{pchip(ico("plus"), aria="More " + label.lower(), sq=True)}</div>')
GESTURES = {'DRAG', 'WHEEL', 'CLICK', 'STICK', 'TAP'}
def hint(keys, action):
    ks = ''.join(f'<span class="h full">{k}</span>' if k in GESTURES else f'<span class="key">{k}</span>' for k in keys)
    return f'<span class="hint">{ks}<span class="h half">{action}</span></span>'
def hints(*hs):
    return '<div class="row" style="gap: 16px; justify-content: center">' + '<span class="hsep"></span>'.join(hs) + '</div>'
SEP = '<span class="hsep" style="height: 32px"></span>'
plate = f'''<div class="plate" style="position: absolute; top: 16px; left: 50%; transform: translateX(-50%); padding: 16px; display: flex; flex-direction: column; align-items: stretch; gap: 16px">
<div class="row" style="gap: 16px">{pchip("EXIT", "cancel act")}{SEP}{stepper("SPEED", "8", 40)}{SEP}{stepper("FOV", "70", 56)}</div>
{R}
<div class="col" style="gap: 8px">
{hints(hint(["WASD"], "FLY"), hint(["E", "Q"], "UP DOWN"), hint(["DRAG"], "TO LOOK"), hint(["WHEEL"], "FOV"))}
{hints(hint(["Z", "X"], "SPEED"), hint(["CLICK"], "TO HIDE"), hint(["P"], "EXIT"))}
</div>
</div>'''
def updown(label, key):
    return chip(f'<span>{label}</span><span class="key">{key}</span>', 'act', style=f'height: 48px; width: 168px; {F24}')
photo = f'''<img class="scene" src="{SCENE}" alt="">
{plate}
<div class="col" style="position: absolute; right: 16px; bottom: 16px; gap: 8px; align-items: flex-end">
<div class="plate col" style="padding: 16px; gap: 8px">{updown("UP", "E")}{updown("DOWN", "Q")}</div>
<div class="plate row" style="padding: 12px 16px; gap: 16px"><span class="h full">TOUCH</span><span class="hsep"></span>{hint(["DRAG"], "TO LOOK")}<span class="hsep"></span>{hint(["STICK"], "TO FLY")}<span class="hsep"></span>{hint(["TAP"], "TO HIDE")}</div>
</div>'''
page('Photo.dc.html', 'Photo mode overlay', 1360, 765, 'PHOTO', photo)

# ---------- TILE 16 BANNER AND TOAST ----------
banner = f'''<img class="scene blur" src="{SCENE}" alt="">
<div style="position: absolute; inset: 0; background: rgba(11,12,13,.4)"></div>
<div style="position: absolute; top: 56px; left: 50%; transform: translateX(-50%); height: 28px; padding: 0 24px; display: flex; align-items: center; background: rgba(20,22,24,.85); border-bottom: 1px solid #DEE4EC; box-shadow: 0 6px 16px -6px rgba(222,228,236,.45)">
<span class="h full" style="text-transform: none">DOORS AT NINE, ECLIPSE OPENS</span></div>
<div class="row" style="position: absolute; top: 100px; left: 50%; transform: translateX(-50%); gap: 8px">
<div class="glass pill full">{ico("moon","ico s")}+20 MOON MEAL</div>
<div class="glass pill full">{ico("gift","ico s")}GIFT FROM MINJI</div>
</div>
<p class="note" style="position: absolute; top: 160px; left: 0; right: 0; text-align: center">STAFF BANNER KEEPS THE TYPED CASE | TOASTS SIT UNDER THE TOP BAR</p>
<div class="row" style="position: absolute; left: 50%; bottom: 40px; transform: translateX(-50%); gap: 16px">
{prompt("E", "SIT")}{prompt("E", "JOIN", "JUMPSTYLE PAIR")}
</div>
<div class="row" style="position: absolute; right: 40px; bottom: 40px; gap: 16px; align-items: flex-end">
<button type="button" class="disc on" aria-label="Run">{ico("run")}</button>
<button type="button" class="disc" aria-label="Jump" style="width: 96px; height: 96px">{ico("jump","ico l")}</button>
</div>'''
page('Banner.dc.html', 'Banner, toasts, sprint and prompts', 1240, 518, 'BANNER AND TOAST', banner)

# ---------- TILE 17 TIPSY EDGE ----------
OP = {24: .6, 48: .75, 72: .85, 96: .95}
def band(side, d):
    c0, c1 = f'rgba(20,22,24,{OP[d]})', 'rgba(20,22,24,0)'
    dirs = {'top': ('top:0;left:0;right:0;height', 'to bottom'), 'bottom': ('bottom:0;left:0;right:0;height', 'to top'),
            'left': ('left:0;top:0;bottom:0;width', 'to right'), 'right': ('right:0;top:0;bottom:0;width', 'to left')}
    pos, g = dirs[side]
    return f'<div style="position:absolute;{pos}:{d}px;background:linear-gradient({g},{c0},{c1})"></div>'
def tip(level, d):
    bands = ''.join(band(s, d) for s in ('top', 'bottom', 'left', 'right'))
    return (f'<div style="position: relative; width: 368px; height: 207px; border-radius: 10px; overflow: hidden; border: 1px solid rgba(222,228,236,.14)">'
            f'<img class="scene blur" src="{SCENE}" alt="">{bands}'
            f'<div class="glass pill sm full" style="position:absolute;left:50%;bottom:16px;transform:translateX(-50%)">LEVEL {level}</div></div>')
tipsy = f'''<div class="g2" style="position: absolute; left: 144px; top: 64px; width: 752px; gap: 16px">{tip(1, 24)}{tip(2, 48)}{tip(3, 72)}{tip(4, 96)}</div>
<p class="note" style="position: absolute; left: 0; right: 0; bottom: 24px; text-align: center">DARK GLASS CREEPS IN FROM ALL FOUR EDGES | CENTRE STAYS CLEAR</p>'''
page('Tipsy.dc.html', 'Tipsy screen edge levels', 1040, 560, 'TIPSY EDGE', tipsy)

# ---------- TILE 18 LOADING ----------
loading = '''<div style="position: absolute; inset: 0; background: rgba(20,22,24,.6); box-shadow: inset 0 0 0 2px rgba(222,228,236,.08)"></div>
<div class="col" style="position: absolute; inset: 0; align-items: center; justify-content: center; gap: 12px">
<span class="ko" style="font-family: 'Noto Sans KR', sans-serif; font-weight: 500; font-size: 112px; line-height: 1; color: #DEE4EC; text-shadow: 0 0 28px rgba(222,228,236,.35)">달빛</span>
<span style="font-size: 48px; line-height: 1; letter-spacing: .16em; padding-left: .16em; color: #DEE4EC; text-shadow: 0 0 22px rgba(222,228,236,.3)">MOONLIGHT</span>
</div>'''
page('Loading.dc.html', 'Loading screen', 920, 518, 'LOADING', loading)
print('band c ok')
