from kit import *

def kv(label, value, vcls='full', lcls='half'):
    return f'<div class="sb" style="min-height:24px"><span class="h {lcls}">{label}</span><span class="h {vcls}">{value}</span></div>'
def group(head, rows, right=None, rcls='half'):
    r = f'<span class="h {rcls}">{right}</span>' if right else ''
    return f'<div class="col" style="gap:8px"><div class="sb"><span class="h full">{head}</span>{r}</div>{"".join(rows)}</div>'
R = '<div class="rule"></div>'
CENTER = 'position: absolute; left: 0; right: 0; top: 64px; display: flex; justify-content: center; align-items: flex-start'

# ---------- TILE 8 MOON ALBUM / STATS / EVENTS ----------
CARD = 'aspect-ratio: 3 / 4; border-radius: 10px; position: relative; overflow: hidden; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px'
def card_star(n):
    return (f'<div style="{CARD}; background: #1a1d24; border: 2px solid rgba(222,228,236,.4)" role="img" aria-label="Photocard {n}, collected">'
            f'<svg viewBox="0 0 60 80" style="width:70%;height:auto" fill="none" stroke="#DEE4EC" stroke-width="1.4" stroke-linecap="round" aria-hidden="true">'
            f'<circle cx="30" cy="30" r="11"/><path d="M8 78c2-17 11-26 22-26s20 9 22 26"/><path d="M21 26c3-7 15-7 18 0"/></svg>'
            f'<span class="full" style="position:absolute;top:8px;right:8px">{ico("star","ico s")}</span>'
            f'<span class="h half" style="position:absolute;left:10px;bottom:8px">0{n}</span></div>')
def card_missing(n):
    return (f'<div style="{CARD}; border: 2px dashed rgba(222,228,236,.22)" role="img" aria-label="Photocard {n}, missing">'
            f'<svg viewBox="0 0 60 80" style="width:70%;height:auto;position:absolute;top:18%" fill="none" stroke="rgba(222,228,236,.14)" stroke-width="1.4" stroke-dasharray="3 3" aria-hidden="true">'
            f'<circle cx="30" cy="30" r="11"/><path d="M8 78c2-17 11-26 22-26s20 9 22 26"/></svg>'
            f'<span class="low" style="font-size:28px;position:relative">?</span>'
            f'<span class="h low" style="position:absolute;left:10px;bottom:8px">0{n}</span></div>')
def card_flipped(n):
    return (f'<div style="{CARD}; background: #141618; border: 2px solid #DEE4EC" role="img" aria-label="Photocard {n}, back">'
            f'<span class="full">{ico("moon","ico m")}</span><span class="h full" style="letter-spacing:.08em">COLLECTED</span><span class="h half" style="letter-spacing:.04em">2100.11.01</span></div>')

album = f'''<div class="glass panel" style="width: 384px">
{moon_header("ALBUM")}
<div class="sb"><span class="h full">PHOTOCARDS</span><span class="h half">2 OF 5</span></div>
<div class="g3">{card_star(1)}{card_flipped(2)}{card_missing(3)}{card_missing(4)}{card_missing(5)}</div>
{chip("HOLD", "act w")}
</div>'''
stats = f'''<div class="glass panel" style="width: 384px">
{moon_header("STATS")}
{group("AT THE TABLE", [kv("MEALS EATEN","42"),kv("PERFECTLY GRILLED","17"),kv("BURNT","3"),kv("TOASTS","9"),kv("BANCHAN REFILLS","12")])}
{R}
{group("ON SHIFT", [kv("SHIFTS","4"),kv("TRAYS CARRIED","61"),kv("DRINKS MIXED","8"),kv("GUESTS SEATED","20"),kv("TRACKS PLAYED","15")])}
{R}
{group("OUT AND ABOUT", [kv("VENUES VISITED","3"),kv("CELEBRITIES MET","2"),kv("PHOTOCARDS","6"),kv("UMBRA FOUND","YES"),kv("NIGHTS OUT","5")])}
</div>'''
events = f'''<div class="glass panel" style="width: 384px">
{moon_header("EVENTS")}
{group("EVENT", [kv("STARTED BY","AUTOMATIC"),kv("ENDS","AT DAWN")], "ON")}
{R}
{group("SCHEDULE", [kv("NIGHT 7","TONIGHT","full","full"),kv("NIGHT 10","TOMORROW"),kv("NIGHT 13","IN 2 NIGHTS")], "EVERY 3 NIGHTS")}
{R}
{group("SERVER", [kv("PLAYERS","12"),kv("TIME","21:40"),kv("WEATHER","CLEAR"),kv("CROWD","BUSY")])}
</div>'''
info = f'''<div style="{CENTER}; gap: 24px">{album}{stats}{events}</div>'''
page('MoonInfo.dc.html', 'Moon panel album, stats and events', 1260, 900, 'MOON ALBUM STATS EVENTS', info)

# ---------- TILE 9 MENU ----------
def menu_panel(cat, rows):
    return (f'<div class="glass panel" style="width: 440px">{menu_title()}{cats(cat)}{R}'
            f'<div class="col" style="gap:8px">{"".join(rows)}</div>{R}{order_bar()}{order_buttons()}</div>')
grill = menu_panel('GRILL', [
    item_row('meat', 'SAMGYEOPSAL', 'PORK BELLY', counter(0)),
    item_row('meat', 'MOKSAL', 'PORK NECK', counter(0)),
    item_row('meat', 'HANWOO RIBEYE', 'KOREAN BEEF RIBEYE', counter(2)),
    item_row('moon', 'MOONRISE CUT', 'SOY-PEAR GLAZED SHORT RIB', counter(0), tag='UNBROKEN'),
])
drinks = menu_panel('DRINKS', [
    item_row('bottle', 'SOJU', 'ORIGINAL, SERVED ICE COLD', counter(0)),
    item_row('glass', 'SOMAEK', 'SOJU STIRRED INTO BEER', counter(0)),
    item_row('glass', 'MOONWATER', 'YUJA SODA, BLUE TO VIOLET', counter(0)),
    item_row('glass', 'HALO', 'OMIJA AND PEAR, NO ALCOHOL', counter(0)),
])
side = f'''<div class="col" style="gap: 8px; width: 440px">
<span class="note">SEVENTH CATEGORY | ONLY ONCE UMBRA IS FOUND</span>
<div class="glass panel">{cats("GRILL", extra=True)}</div>
<span class="note" style="margin-top: 16px">SETS, PLATES AND DESSERTS SAMPLES</span>
<div class="glass panel">
<div class="col" style="gap:8px"><span class="h half">SETS</span>
{item_row("cloche", "MOONLIGHT SET", "PORK AND BEEF FOR THE TABLE", counter(0))}</div>
{R}
<div class="col" style="gap:8px"><span class="h half">PLATES</span>
{item_row("bowl", "DOENJANG JJIGAE", "SOYBEAN PASTE STEW", counter(0))}
{item_row("bowl", "REFILL BANCHAN", "MORE SIDES, ON THE HOUSE", counter(0))}</div>
{R}
<div class="col" style="gap:8px"><span class="h half">DESSERTS</span>
{item_row("bingsu", "CLOUDLINE BINGSU", "SHAVED MILK ICE, INJEOLMI", counter(0))}</div>
</div>
</div>'''
menu = f'''<div style="{CENTER}; top: 60px; gap: 24px">
<div class="col" style="gap:8px"><span class="note">GRILL</span>{grill}</div>
<div class="col" style="gap:8px"><span class="note">DRINKS</span>{drinks}</div>
{side}
</div>'''
page('Menu.dc.html', 'Menu item list and categories', 1432, 900, 'MENU', menu)

# ---------- TILE 10 YOUR ORDERS ----------
def orow(text, state, lit=False):
    cls = 'hirow' if lit else ''
    pad = '' if lit else 'padding: 8px 12px; margin: 0 -12px;'
    return f'<div class="sb {cls}" style="{pad}"><span class="t full">{text}</span><span class="h {"full" if lit else "half"}">{state}</span></div>'
yo = '<span class="h full">YOUR ORDERS</span>'
cj = lambda check='': f'<div class="g2">{chip("CHECK", check + " act w")}{chip("JOIN", "act w")}</div>'
card1 = f'''<div class="glass panel" style="width: 440px">{order_bar()}{order_buttons()}{R}{yo}
<div class="col" style="gap:0">{orow("2 X SAMGYEOPSAL, +1 MORE", "COOKING", lit=True)}{orow("1 X SOJU", "POURING")}</div></div>'''
card2 = f'''<div class="glass panel" style="width: 440px">{order_bar()}
<div class="col">{chip("WAIT FOR DELIVERY", "na act w")}{cj()}</div>{R}{yo}
<div class="col" style="gap:0">{orow("2 X HANWOO RIBEYE", "SENT")}{orow("1 X DOENJANG JJIGAE", "PREPARING")}{orow("1 X MOONRISE CUT", "CHEF&#39;S PLATE")}{orow("2 X SOMAEK", "ON ITS WAY")}</div></div>'''
variant = f'''<div class="glass panel" style="width: 440px">{chip("TABLE FULL", "na act w")}</div>'''
card3 = f'''<div class="glass panel" style="width: 440px">{order_bar()}
<div class="col">{chip("ORDER", "act w")}{cj("na")}</div>{R}{yo}
<div class="col" style="gap:8px"><div class="sb"><span class="msg full">THANK YOU</span><span class="msg full">0 WON</span></div>
<span class="t half">NO OPEN ORDERS</span></div></div>'''
orders = f'''<div class="col" style="position: absolute; left: 34px; top: 56px; gap: 8px">
<span class="note">ORDERING</span>{card1}
<span class="note" style="margin-top: 16px">WAITING | ONE CHECK AND ONE JOIN PER TABLE</span>{card2}
<span class="note" style="margin-top: 16px">ORDER BUTTON VARIANT | TABLE FULL</span>{variant}
<span class="note" style="margin-top: 16px">AFTER THE CHECK</span>{card3}</div>'''
page('Orders.dc.html', 'Order bar, your orders and check', 508, 1200, 'YOUR ORDERS', orders)

# ---------- TILE 11 SEND ----------
def pick_row(icon, name, eng):
    return item_row(icon, name, eng, act('PICK'))
def table_row(n, seated):
    return item_row('table', f'TABLE {n}', f'{seated} SEATED', act('SEND'))
def stitle(text, mode=True, icon=None):
    i = f'<span class="full" style="display:flex">{ico(icon,"ico s")}</span>' if icon else ''
    btn = act("CANCEL", "cancel") if mode else act("SEND")
    return f'<div class="sb"><div class="row">{i}<span class="h full">{text}</span></div>{btn}</div>'
p1 = f'''<div class="glass panel" style="width: 440px">{stitle("SEND: PICK AN ITEM")}{R}
<div class="col" style="gap:8px">{pick_row("bottle","SOJU","ORIGINAL, SERVED ICE COLD")}{pick_row("glass","SOMAEK","SOJU STIRRED INTO BEER")}{pick_row("glass","MOONWATER","YUJA SODA, BLUE TO VIOLET")}{pick_row("glass","HALO","OMIJA AND PEAR, NO ALCOHOL")}</div></div>'''
p2 = f'''<div class="glass panel" style="width: 440px">{stitle("SEND SOMAEK TO")}{R}
<div class="col" style="gap:8px">{table_row(14, 3)}{table_row(22, 2)}</div></div>'''
p3 = f'''<div class="glass panel" style="width: 440px">{stitle("GIFT SENT", mode=False, icon="check")}{R}
{item_row("glass", "SOMAEK", "TO TABLE 14", '<span class="h half" style="width:120px;text-align:center;flex:none">SENT</span>')}</div>'''
refusals = ['NOBODY SEATED THERE', 'NOT SERVED THERE', 'NOT UNLOCKED', 'THAT IS YOUR TABLE', 'NO TABLE SEATED TO SEND TO']
p4 = '<div class="col" style="gap:8px">' + ''.join(f'<div class="glass panel" style="width: 440px">{stitle(r)}</div>' for r in refusals) + '</div>'
send = f'''<div style="{CENTER}; gap: 16px">
<div class="col" style="gap:8px"><span class="note">1 | PICK AN ITEM | CANCEL LEAVES SEND MODE</span>{p1}</div>
<div class="col" style="gap:8px"><span class="note">2 | PICK A TABLE</span>{p2}</div>
<div class="col" style="gap:8px"><span class="note">3 | SENT</span>{p3}</div>
<div class="col" style="gap:8px"><span class="note">4 | REFUSALS REPLACE THE TITLE</span>{p4}</div>
</div>'''
page('Send.dc.html', 'Send a gift', 1848, 720, 'SEND', send)

# ---------- TILE 12 TABLET AND PLACE ----------
def tablet(inner):
    return (f'<div style="width: 260px; height: 360px; border: 2px solid #B59258; border-radius: 22px; padding: 10px; background: #0d0e0f">'
            f'<div class="glass" style="width:100%;height:100%;position:relative;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px">'
            f'<div class="sb" style="position:absolute;top:14px;left:16px;right:16px"><span class="h half" style="letter-spacing:.08em">달빛 MOONLIGHT</span>'
            f'<span class="h half" style="letter-spacing:.08em">TABLE 12</span></div>{inner}</div></div>')
t1 = tablet(f'<span class="full">{ico("meat","ico l")}</span>{chip("MENU", "on act rowact")}<span class="h half">TAP TO ORDER</span>')
t2 = tablet(f'<span class="full">{ico("cloche","ico l")}</span><span class="msg full">ORDER ON ITS WAY</span><span class="sub half">2 X SAMGYEOPSAL</span>')
t3 = tablet('<span class="msg full">THANK YOU</span><span class="full" style="font-size:48px;line-height:48px;letter-spacing:.01em">0 WON</span>')
planks = ''.join(f'<div style="position:absolute;left:0;right:0;top:{40+i*44}px;height:1px;background:rgba(255,255,255,.04)"></div>' for i in range(7))
world = f'''<div style="position: relative; width: 520px; height: 300px; border-radius: 12px; overflow: hidden; background: #17120f; border: 1px solid rgba(222,228,236,.12)">
{planks}
<div class="glass pill sm full" style="position: absolute; left: 16px; top: 16px">{ico("pin","ico s")}YOUR PLACE IS TABLE 12, SEAT 3</div>
<div class="brassbox t full" style="position: absolute; left: 50%; top: 86px; transform: translateX(-50%); padding: 9px 16px">TABLE 12 | SEAT 3</div>
<div style="position: absolute; left: 50%; top: 124px; width: 1px; height: 48px; background: #B59258; opacity: .6"></div>
<div style="position: absolute; left: calc(50% - 100px); top: 176px; width: 200px; height: 92px; border-radius: 16px; background: #2b2521; box-shadow: 0 0 0 2px #DEE4EC, 0 0 18px rgba(222,228,236,.25)"></div>
<div style="position: absolute; right: 64px; top: 168px; display: flex; flex-direction: column; align-items: center; gap: 8px">
<div style="width: 48px; height: 48px; border-radius: 50%; background: #121212; border: 2px solid #B59258; display: flex; align-items: center; justify-content: center" class="t full" role="img" aria-label="Way back to seat 3">3</div>
<span class="h half">WAY BACK</span></div>
</div>'''
def switch_card(q, a, b):
    return f'<div class="glass panel"><span class="msg full">{q}</span><div class="g2">{chip(a, "on act w")}{chip(b, "cancel act w")}</div></div>'
place = f'''<div class="col" style="gap: 8px; width: 520px">
<span class="note">IN-WORLD | SEAT MAT, PLACE LABEL, WAY-BACK DISC</span>
{world}
<span class="note" style="margin-top: 16px">BOTTOM-CENTRE SWITCH CARDS</span>
{switch_card("SWITCH TO SEAT 5?", "SWITCH", "KEEP SEAT 3")}
{switch_card("JOIN TABLE 14, SEAT 2?", "JOIN", "KEEP TABLE 12, SEAT 3")}
</div>'''
tab = f'''<div style="{CENTER}; gap: 40px">
<div class="col" style="gap: 8px"><span class="note">WALL TABLET | MENU PROMPT | ON ITS WAY | THANK YOU</span><div class="row" style="gap: 24px">{t1}{t2}{t3}</div></div>
{place}
</div>'''
page('Tablet.dc.html', 'Table tablet and place labels', 1432, 720, 'TABLET AND PLACE', tab)
print('band b ok')
