#!/usr/bin/env python3
"""Energy X demo dispatch — integer reference (oracle) for the Ruby port.

Pure functions, integers only. One step = 15 minutes. Units: Wh, micro-euro (EUR/MWh x Wh).
Run:  python3 sim_reference.py scenario.json   -> prints golden vectors as JSON.
The Ruby service EnergyX::Tick must reproduce every number this file prints.
"""
import json, sys

LIMIT_WH = 360_000          # grid limit per step for the 3.6 MW park (1.44 MW)
LIGHT_FULL_WH = 30_000      # always-on streetlight load per step (120 kW district)
UNIT_WH = 5_000_000         # one container: 5 MWh nameplate
EXPORT_FROM, EXPORT_TO = 74, 90   # leftover export window: steps 74..89 (18:30-22:30)

def new_state():
    return dict(step=24, day=0, stored=0, units=0,
                pack_wh=0, ert=0, ert_issued=0, ert_used=0,
                d_charge_in=0, d_curtailed=0, d_delivered=0, d_unmet=0, d_lights=0, d_packs=0, d_grid=0, d_light_saved=0,
                gain_total=0, delivered_total=0, revenue_ueur=0, container_steps=0, support_wh=0)

def pack_req(sc, pack_wh, i):
    """Reserved monthly Wh -> request in step i. round_half_up(pack_wh / 30 * weight / 108)."""
    return (pack_wh * sc['pack_weight'][i] + 1620) // 3240

def step(sc, st, fault=False, support=False):
    """Advance one 15-minute step. Returns (new_state, row). Never mutates st."""
    s = dict(st)
    i = s['step'] % 96
    N = s['units'] * UNIT_WH
    C = N - N // 10                 # dispatchable capacity above the 10% floor
    P = N // 8                      # 2-hour battery: max Wh per step
    live = s['units'] > 0
    G = sc['gen_wh'][i]
    A = max(0, G - LIMIT_WH)        # energy above the grid limit; only this may charge
    lights_on = i >= 74 or i < 24
    req_l = sc['light_req_wh'][i] if live else 0
    req_p = pack_req(sc, s['pack_wh'], i) if live else 0
    if lights_on and not fault:
        s['d_light_saved'] += LIGHT_FULL_WH - sc['light_req_wh'][i]

    K = 0 if fault else min(s['stored'], P)
    d_g = K if support else 0; K -= d_g          # blackout support takes all power first
    d_l = min(req_l, K); K -= d_l                # then streetlights (municipal priority)
    d_p = min(req_p, K); K -= d_p                # then EnergyPass packs
    d_x = 0                                      # then leftover export in the evening peak
    if not fault and not support and EXPORT_FROM <= i < EXPORT_TO:
        need = 0
        j = i + 1
        while not (24 <= j % 96 < 72):           # demand still to serve until 06:00
            need += pack_req(sc, s['pack_wh'], j % 96) + sc['light_req_wh'][j % 96]
            j += 1
        spare = s['stored'] - d_l - d_p - need
        d_x = max(0, min(K, spare // max(1, EXPORT_TO - i))) if spare > 0 else 0
    delivered = d_g + d_l + d_p + d_x
    unmet = (req_l - d_l) + (req_p - d_p)
    s['stored'] -= delivered

    charge_in = gain = 0
    if delivered == 0 and A > 0 and not fault:
        need_in = -(-(max(0, C - s['stored']) * 10) // 9)     # ceil
        charge_in = min(A, P, need_in)
        gain = charge_in * 9 // 10               # 90% efficiency, booked at charge
        if gain == 0:
            charge_in = 0
        s['stored'] += gain
        s['d_curtailed'] += A - charge_in
        s['d_charge_in'] += charge_in
        s['gain_total'] += gain

    if d_p > 0 and s['pack_wh'] > 0:             # Eleni's share of pack deliveries
        e = min(s['ert'], d_p * s['ert_issued'] // s['pack_wh'])
        s['ert'] -= e; s['ert_used'] += e
    if support:
        s['support_wh'] += d_g

    price = sc['price_eur_mwh'][i]
    s['revenue_ueur'] += delivered * price
    s['container_steps'] += s['units']
    s['d_delivered'] += delivered; s['d_unmet'] += unmet
    s['d_lights'] += d_l; s['d_packs'] += d_p; s['d_grid'] += d_x + d_g
    s['delivered_total'] += delivered

    if fault: kind = 'grid_fault'
    elif d_g > 0: kind = 'grid_support'
    elif gain > 0: kind = 'charge'
    elif delivered > 0: kind = 'delivery'
    elif A > 0: kind = 'curtail'
    else: kind = None
    if unmet > 0 and not fault: kind = 'unmet'

    soc_pct = ((N // 10 + s['stored']) * 100 // N) if N else 0
    row = dict(step=s['step'], gen_wh=G, excess_wh=A, charge_in_wh=charge_in, gain_wh=gain,
               lights_wh=d_l, packs_wh=d_p, export_wh=d_x, support_wh=d_g, unmet_wh=unmet,
               stored_wh=s['stored'], soc_pct=soc_pct, price_eur_mwh=price, event=kind)
    s['step'] += 1
    if s['step'] % 96 == 0:
        row['day_closed'] = {k: s[k] for k in ('d_charge_in', 'd_curtailed', 'd_delivered', 'd_unmet', 'd_lights', 'd_packs', 'd_grid', 'd_light_saved')}
        s['day'] += 1
        for k in ('d_charge_in', 'd_curtailed', 'd_delivered', 'd_unmet', 'd_lights', 'd_packs', 'd_grid', 'd_light_saved'):
            s[k] = 0
    return s, row

def run(sc, st, n, **kw):
    rows = []
    for _ in range(n):
        st, r = step(sc, st, **kw)
        rows.append(r)
    return st, rows

def vectors(sc):
    out = {}
    # V1: seed pre-run. 168 steps from 06:00 with no battery.
    st, rows = run(sc, new_state(), 168)
    out['v1_seed_prerun'] = dict(steps=168, end_step=st['step'], stored=st['stored'],
        first_day_closed=[r['day_closed'] for r in rows if 'day_closed' in r][0],
        curtailed_last_96=sum(r['excess_wh'] - r['charge_in_wh'] for r in rows[-96:]))
    seed = st
    # V2: one container goes live at step 192, no packs, two days.
    st = dict(seed, units=1)
    st, rows = run(sc, st, 192)
    out['v2_battery_no_packs'] = dict(days=[r['day_closed'] for r in rows if 'day_closed' in r],
        rows_at={str(k): rows[k - 192] for k in (192 + 48, 192 + 76, 192 + 84)},
        end=dict(stored=st['stored'], gain_total=st['gain_total'], delivered_total=st['delivered_total'], revenue_ueur=st['revenue_ueur'], container_steps=st['container_steps']))
    # V3: container live, 90 MWh/month of packs reserved, Eleni holds 150 kWh, three days.
    st = dict(seed, units=1, pack_wh=90_000_000, ert=150_000, ert_issued=150_000)
    st, rows = run(sc, st, 288)
    out['v3_battery_with_packs'] = dict(days=[r['day_closed'] for r in rows if 'day_closed' in r],
        rows_at={str(k): rows[k - 192] for k in (192 + 76, 192 + 84, 192 + 92)},
        end=dict(stored=st['stored'], ert=st['ert'], ert_used=st['ert_used'], gain_total=st['gain_total'], delivered_total=st['delivered_total'], revenue_ueur=st['revenue_ueur']))
    assert st['stored'] == st['gain_total'] - st['delivered_total']
    assert st['ert_issued'] == st['ert'] + st['ert_used']
    # V4: blackout at 20:00 on a charged battery: one fault step, then support until empty.
    st = dict(seed, units=1)
    st, _ = run(sc, st, 80)                       # to 20:00 of the first live day
    st, f = step(sc, st, fault=True)
    sup = []
    for _ in range(4):
        st, r = step(sc, st, support=True); sup.append(r)
    out['v4_blackout'] = dict(fault_row=f, support_rows=sup, support_wh=st['support_wh'], stored=st['stored'])
    # V5: pack request table for 90 MWh/month.
    out['v5_pack_req_90mwh'] = [pack_req(sc, 90_000_000, i) for i in range(96)]
    out['city_saved_per_day_wh'] = sum(LIGHT_FULL_WH - sc['light_req_wh'][i] for i in range(96) if i >= 74 or i < 24)
    return out

if __name__ == '__main__':
    sc = json.load(open(sys.argv[1]))
    print(json.dumps(vectors(sc), indent=1, sort_keys=True))
