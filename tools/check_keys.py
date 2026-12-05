#!/usr/bin/env python3
"""Static checks (no Godot needed): localization key coverage, scene script paths, JSON validity, bracket balance."""
import json, re, glob, os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(root)
ok = True
en = json.load(open('data/localization/en.json')); km = json.load(open('data/localization/km.json'))
keys = {'stat_hp','stat_mp','stat_atk','stat_def','stat_speed','stat_crit','language','graphics','shadows','vibration','music','sfx','low','medium','high','tab_weapon','tab_armor','tab_potion'}
for f in glob.glob('scripts/**/*.gd', recursive=True):
    s = open(f).read()
    keys |= set(re.findall(r'Loc\.t\("([a-z0-9_]+)"', s)) | set(re.findall(r'title_key = "([a-z0-9_]+)"', s))
    for pair, close in (('(', ')'), ('[', ']'), ('{', '}')):
        if s.count(pair) != s.count(close):
            print('BRACKET MISMATCH', f, pair, s.count(pair), s.count(close)); ok = False
    if '\t' not in s and '\n    ' in s:
        print('space indentation?', f)
def walk(o):
    if isinstance(o, dict):
        for k, v in o.items():
            if k in ('name_key', 'desc_key', 'objective_key') and isinstance(v, str): keys.add(v)
            else: walk(v)
    elif isinstance(o, list):
        for v in o: walk(v)
for n in ('characters', 'items', 'skills', 'enemies', 'worlds'):
    walk(json.load(open(f'data/{n}.json')))
for lang, d in (('en', en), ('km', km)):
    miss = sorted(k for k in keys if k not in d and k != 'tab_')
    if miss: print('missing in', lang, miss); ok = False
for f in glob.glob('scenes/**/*.tscn', recursive=True):
    for p in re.findall(r'path="res://([^"]+)"', open(f).read()):
        if not os.path.exists(p): print('missing', p, 'in', f); ok = False
sc = open('scripts/core/game.gd').read()
for p in re.findall(r'"res://(scenes/[^"]+)"', sc):
    if not os.path.exists(p): print('missing scene', p); ok = False
for p in re.findall(r'preload\("res://([^"]+)"\)', ''.join(open(f).read() for f in glob.glob('scripts/**/*.gd', recursive=True))):
    if not os.path.exists(p): print('missing preload', p); ok = False
print('keys checked:', len(keys), '| OK' if ok else '| PROBLEMS')
sys.exit(0 if ok else 1)
