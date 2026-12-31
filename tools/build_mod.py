#!/usr/bin/env python3
"""Ability Draft (Civ VI) - generator of the per-slot transport files.

The lobby host writes every slot's pick numbers as bits into the game settings:
POCD_S<slot>_<cat>_B<bit> = 1 (cat: L leader, C civilization, D district, B building,
I improvement, U unit). For every such bit the .modinfo has a ConfigurationValueMatches
criterion and a tiny UpdateDatabase action (Data/S/S<ss>_<cat><bit>.sql) that inserts one
row into POCD_SlotBits; Data/POCD_Apply.sql then turns the bits into traits.

This script regenerates only the generated parts and leaves everything hand-written alone:
  * Data/S/*.sql (old files there are removed),
  * in the .modinfo: the C_POCD_S* criteria, the A_POCD_S* actions and the Data/S/ file list,
  * the POCD_Index block in Data/POCD_Schema.sql and Config/POCD_Config.sql,
  * POCD_Cats (bits per menu) and MaxSlots in Config/POCD_Config.sql.

The pick index is 1-based per menu. Without --pool-db it is read from Data/POCD_Schema.sql
and kept unchanged. With --pool-db (a configuration database, optionally with --gameplay-db
a gameplay database for table-based item categories and unique-item filtering):
  build_mod.py <mod folder> --pool-db DebugConfiguration.sqlite --gameplay-db DebugGameplay.sqlite
keeps the existing POCD_Index numbers of every item already in the index (saves and old
indices stay valid) and appends new entities sorted by name at the end of their category.
Item categories come from the gameplay tables (Districts, Buildings, Improvements, Units),
NOT from type name prefixes (some unique buildings are named LEADER_BUILDING_*).
Options: --slots 14 (slots with bits), --domain Players:Expansion2_Players,
--gamecore Expansion2 ('' for none), --resort (ignore old index order and rebuild sorted),
--check (only report whether anything would change).
"""
import argparse, glob, os, re, sqlite3, sys

CATS = ['L', 'C', 'D', 'B', 'I', 'U']
ITEM_PREFIX = {'D': 'DISTRICT_', 'B': 'BUILDING_', 'I': 'IMPROVEMENT_', 'U': 'UNIT_'}
CAT_TABLE = {'D': ('Districts', 'DistrictType'), 'B': ('Buildings', 'BuildingType'),
             'I': ('Improvements', 'ImprovementType'), 'U': ('Units', 'UnitType')}
IDX_ROW = re.compile(r"^\('([LCDBIU])', (\d+), '([A-Za-z0-9_]+)'\)[,;]$")
IDX_HEAD = 'INSERT OR REPLACE INTO POCD_Index (Cat, Idx, Entity) VALUES\n'


def read(p):
    with open(p, encoding='utf-8', newline='') as f:
        return f.read()


def write(p, s, check, changes):
    old = read(p) if os.path.exists(p) else None
    if old == s:
        return
    changes.append(p)
    if not check:
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, 'w', encoding='utf-8', newline='') as f:
            f.write(s)


def index_from_sql(path):
    idx = {c: {} for c in CATS}
    s = read(path)
    a = s.index(IDX_HEAD) + len(IDX_HEAD)
    for line in s[a:].split('\n'):
        m = IDX_ROW.match(line)
        if not m:
            raise SystemExit('unexpected line in the POCD_Index block of %s: %r' % (path, line))
        idx[m.group(1)][int(m.group(2))] = m.group(3)
        if line.endswith(';'):
            break
    out = {}
    for c in CATS:
        n = len(idx[c])
        if sorted(idx[c]) != list(range(1, n + 1)):
            raise SystemExit('index %s is not 1..%d' % (c, n))
        out[c] = [idx[c][i] for i in range(1, n + 1)]
    return out


def index_from_db(db, domain, gameplay_db=None, old_index=None, resort=False):
    g = sqlite3.connect('file:%s?mode=ro' % db, uri=True)
    q = lambda s, *a: [r[0] for r in g.execute(s, a)]
    out = {
        'L': sorted(set(t for t in q('SELECT LeaderType FROM Players WHERE Domain = ?', domain)
                        if t and t != 'LEADER_SPECTATOR')),
        'C': sorted(set(t for t in q('SELECT CivilizationType FROM Players WHERE Domain = ?', domain) if t)),
    }

    # gameplay tables for item category (by table, never by prefix) and unique-major-trait filter
    item_table_cat = {}
    item_trait = {}
    major_traits = set()
    if gameplay_db:
        gp = sqlite3.connect('file:%s?mode=ro' % gameplay_db, uri=True)
        for cat, (tbl, col) in CAT_TABLE.items():
            for ent, tr in gp.execute('SELECT %s, TraitType FROM %s' % (col, tbl)):
                item_table_cat[ent] = cat
                item_trait[ent] = tr
        for r in gp.execute("SELECT ct.TraitType FROM CivilizationTraits ct JOIN Civilizations c "
                            "ON c.CivilizationType = ct.CivilizationType "
                            "WHERE c.StartingCivilizationLevelType = 'CIVILIZATION_LEVEL_FULL_CIV'"):
            if r[0]:
                major_traits.add(r[0])
        for r in gp.execute("SELECT lt.TraitType FROM LeaderTraits lt JOIN CivilizationLeaders cl "
                            "ON cl.LeaderType = lt.LeaderType JOIN Civilizations cv "
                            "ON cv.CivilizationType = cl.CivilizationType "
                            "WHERE cv.StartingCivilizationLevelType = 'CIVILIZATION_LEVEL_FULL_CIV'"):
            if r[0]:
                major_traits.add(r[0])
        gp.close()

    old_cat_of = {}
    if old_index:
        for c in CATS:
            for e in old_index[c]:
                old_cat_of[e] = c

    items = set(q('SELECT DISTINCT Type FROM PlayerItems WHERE Domain = ?', domain))
    for c in ('D', 'B', 'I', 'U'):
        out[c] = []
    for t in sorted(items):
        if not t:
            continue
        cat = item_table_cat.get(t) or old_cat_of.get(t)
        if cat is None:
            for cc, pre in ITEM_PREFIX.items():
                if t.startswith(pre):
                    cat = cc
                    break
        if cat not in ('D', 'B', 'I', 'U'):
            continue
        # unique items only: trait of a major civilization or one of its leaders (when known)
        if gameplay_db and major_traits:
            tr = item_trait.get(t)
            if tr is not None and tr not in major_traits:
                continue
            if tr is None and not (old_cat_of.get(t) == cat):
                continue
        out[cat].append(t)
    for c in ('D', 'B', 'I', 'U'):
        out[c] = sorted(set(out[c]))

    if old_index and not resort:
        merged = {}
        for c in CATS:
            kept = list(old_index[c])
            seen = set(kept)
            for e in out[c]:
                if e not in seen:
                    kept.append(e)
                    seen.add(e)
            merged[c] = kept
        out = merged
    return out


def index_block(index):
    rows = ["('%s', %d, '%s')" % (c, i + 1, e) for c in CATS for i, e in enumerate(index[c])]
    return IDX_HEAD + ',\n'.join(rows) + ';\n'


def replace_index(s, index, path):
    a = s.index(IDX_HEAD)
    b = s.index(';\n', a) + 2
    return s[:a] + index_block(index) + s[b:]


def gen_slots(bits, slots):
    for s in range(slots):
        for c in CATS:
            for b in range(bits[c]):
                yield s, c, b


def criterion(s, c, b, gamecore):
    x = 'POCD_S%d_%s_B%d' % (s, c, b)
    t = ('\t\t<Criteria id="C_%s">\n'
         '\t\t\t<ConfigurationValueMatches>\n'
         '\t\t\t\t<Group>Game</Group>\n'
         '\t\t\t\t<ConfigurationId>%s</ConfigurationId>\n'
         '\t\t\t\t<Value>1</Value>\n'
         '\t\t\t</ConfigurationValueMatches>\n') % (x, x)
    if gamecore:
        t += '\t\t\t<GameCoreInUse>%s</GameCoreInUse>\n' % gamecore
    return t + '\t\t</Criteria>\n'


def slot_file(s, c, b):
    return 'Data/S/S%02d_%s%d.sql' % (s, c, b)


def action(s, c, b):
    x = 'POCD_S%d_%s_B%d' % (s, c, b)
    return ('\t\t<UpdateDatabase id="A_%s" criteria="C_%s">\n'
            '\t\t\t<Properties>\n'
            '\t\t\t\t<LoadOrder>900100</LoadOrder>\n'
            '\t\t\t</Properties>\n'
            '\t\t\t<File>%s</File>\n'
            '\t\t</UpdateDatabase>\n') % (x, x, slot_file(s, c, b))


def strip_blocks(s, start_re, end_tag):
    first = None
    while True:
        m = re.search(start_re, s)
        if not m:
            return s, first
        a = s.rfind('\n', 0, m.start()) + 1
        b = s.index(end_tag, m.end()) + len(end_tag)
        b = s.index('\n', b) + 1
        if first is None or a < first:
            first = a
        s = s[:a] + s[b:]


def build_modinfo(s, bits, slots, gamecore):
    keys = list(gen_slots(bits, slots))
    s, at = strip_blocks(s, r'<Criteria id="C_POCD_S\d+_', '</Criteria>')
    if at is None:
        at = s.index('\t</ActionCriteria>')
    s = s[:at] + ''.join(criterion(*k, gamecore) for k in keys) + s[at:]
    s, at = strip_blocks(s, r'<UpdateDatabase id="A_POCD_S\d+_', '</UpdateDatabase>')
    if at is None:
        m = re.search(r'<UpdateDatabase id="POCD_SCHEMA"', s)
        b = s.index('</UpdateDatabase>', m.end())
        at = s.index('\n', b) + 1
    s = s[:at] + ''.join(action(*k) for k in keys) + s[at:]
    s = re.sub(r'(?m)^\t\t<File>Data/S/[^<]*</File>\n', '', s)
    at = s.index('\t</Files>')
    s = s[:at] + ''.join('\t\t<File>%s</File>\n' % slot_file(*k) for k in keys) + s[at:]
    return s


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('mod')
    ap.add_argument('--slots', type=int, default=14)
    ap.add_argument('--gamecore', default='Expansion2')
    ap.add_argument('--pool-db')
    ap.add_argument('--gameplay-db')
    ap.add_argument('--domain', default='Players:Expansion2_Players')
    ap.add_argument('--resort', action='store_true')
    ap.add_argument('--check', action='store_true')
    a = ap.parse_args()
    mod = a.mod
    schema = os.path.join(mod, 'Data', 'POCD_Schema.sql')
    config = os.path.join(mod, 'Config', 'POCD_Config.sql')
    infos = glob.glob(os.path.join(mod, '*.modinfo'))
    if len(infos) != 1:
        raise SystemExit('expected one .modinfo in %s' % mod)
    old_index = index_from_sql(schema)
    if a.pool_db:
        index = index_from_db(a.pool_db, a.domain, a.gameplay_db, old_index, a.resort)
    else:
        index = old_index
    bits = {c: max(1, len(index[c]).bit_length()) for c in CATS}
    changes = []

    write(schema, replace_index(read(schema), index, schema), a.check, changes)
    cs = replace_index(read(config), index, config)
    cs = re.sub(r"(INSERT OR REPLACE INTO POCD_Cats \(Cat, Bits\) VALUES\n)[^\n]*\n",
                lambda m: m.group(1) + ','.join("('%s', %d)" % (c, bits[c]) for c in CATS) + ';\n', cs)
    cs = re.sub(r"(VALUES \('MaxSlots', )\d+(\);)", lambda m: '%s%d%s' % (m.group(1), a.slots, m.group(2)), cs)
    write(config, cs, a.check, changes)

    keep = set()
    for s, c, b in gen_slots(bits, a.slots):
        p = os.path.join(mod, *slot_file(s, c, b).split('/'))
        keep.add(os.path.normpath(p))
        write(p, '-- POCD_S%d_%s_B%d\nINSERT OR IGNORE INTO POCD_SlotBits (Slot, Cat, Bit) VALUES (%d, \'%s\', %d);\n'
              % (s, c, b, s, c, b), a.check, changes)
    for p in glob.glob(os.path.join(mod, 'Data', 'S', '*')):
        if os.path.normpath(p) not in keep:
            changes.append('remove ' + p)
            if not a.check:
                os.remove(p)

    write(infos[0], build_modinfo(read(infos[0]), bits, a.slots, a.gamecore), a.check, changes)

    print('pool:', ' '.join('%s %d (%d bits)' % (c, len(index[c]), bits[c]) for c in CATS))
    print('slots %d, actions %d, gamecore %r' % (a.slots, sum(bits.values()) * a.slots, a.gamecore))
    print(('would change' if a.check else 'changed'), len(changes), 'file(s)')
    for p in changes[:20]:
        print('  ' + p)
    return 0


if __name__ == '__main__':
    sys.exit(main())
