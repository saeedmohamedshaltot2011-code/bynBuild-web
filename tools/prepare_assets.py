#!/usr/bin/env python3
"""Runs inside the build (GitHub Actions): downloads the Quran text and the reciters
list into assets/, optionally the Quran font, and patches the generated Android files."""
import glob
import json
import os
import re
import sys
import time
import urllib.request


def fetch(urls, tries=5):
    last = None
    for u in urls:
        for i in range(tries):
            try:
                req = urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0'})
                with urllib.request.urlopen(req, timeout=90) as r:
                    return r.read()
            except Exception as e:  # noqa
                last = e
                time.sleep(2 * (i + 1))
    raise RuntimeError('download failed: %s (%s)' % (urls[0], last))


DIAC = re.compile('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]')


def norm(s):
    s = DIAC.sub('', s)
    for a in '\u0671\u0622\u0623\u0625':
        s = s.replace(a, '\u0627')
    return re.sub(r'\s+', ' ', s).strip()


os.makedirs('assets', exist_ok=True)

# ---------- Quran text ----------
raw = json.loads(fetch([
    'https://api.alquran.cloud/v1/quran/quran-uthmani',
    'https://api.alquran.cloud/quran/quran-uthmani',
    'http://api.alquran.cloud/v1/quran/quran-uthmani',
]).decode('utf-8'))
surahs = raw['data']['surahs']
if len(surahs) != 114:
    raise RuntimeError('unexpected surah count %d' % len(surahs))
BSM = 'بسم الله الرحمن الرحيم'
out, total, stripped = [], 0, 0
for s in surahs:
    n = s['number']
    ay = []
    for a in s['ayahs']:
        t = a['text']
        if a['numberInSurah'] == 1 and n not in (1, 9):
            words = t.split(' ')
            if len(words) > 4 and norm(' '.join(words[:4])) == BSM:
                t = ' '.join(words[4:])
                stripped += 1
        ay.append([t, a['juz'], a['page']])
    total += len(ay)
    out.append({'n': n, 'name': s['name'], 'm': 1 if s['revelationType'] == 'Meccan' else 0, 'a': ay})
if total != 6236:
    raise RuntimeError('unexpected ayah count %d' % total)
leftover = sum(1 for s in out if s['n'] not in (1, 9) and norm(s['a'][0][0]).startswith(BSM))
print('Quran OK: 114 surahs, %d ayahs, bismillah stripped from %d surahs, leftover %d' % (total, stripped, leftover))
with open('assets/quran.json', 'w', encoding='utf-8') as f:
    json.dump(out, f, ensure_ascii=False, separators=(',', ':'))

# ---------- Reciters ----------
rj = json.loads(fetch([
    'https://www.mp3quran.net/api/v3/reciters?language=ar',
    'https://mp3quran.net/api/v3/reciters?language=ar',
]).decode('utf-8'))
rs = rj['reciters']
if len(rs) < 150:
    raise RuntimeError('too few reciters: %d' % len(rs))
slim = {'reciters': [{
    'id': r['id'], 'name': r['name'],
    'moshaf': [{'id': m['id'], 'name': m.get('name', ''), 'server': m.get('server', ''),
                'surah_list': m.get('surah_list', '')} for m in r.get('moshaf', [])],
} for r in rs]}
print('Reciters OK: %d' % len(rs))
with open('assets/reciters.json', 'w', encoding='utf-8') as f:
    json.dump(slim, f, ensure_ascii=False, separators=(',', ':'))


# ---------- Tafsir Ibn Kathir (Arabic) ----------
import concurrent.futures
import html as _html


def clean(x):
    if not x:
        return ''
    x = re.sub(r'(?i)<\s*br\s*/?>', '\n', x)
    x = re.sub(r'(?i)</\s*(p|div|h[1-6]|li)\s*>', '\n', x)
    x = re.sub(r'<[^>]+>', '', x)
    x = _html.unescape(x)
    x = re.sub(r'[ \t]+', ' ', x)
    x = re.sub(r'\n\s*\n+', '\n\n', x)
    return x.strip()


def tafsir_surah(n, count):
    base = 'tafsir/ar-tafsir-ibn-kathir/%d.json' % n
    obj = json.loads(fetch([
        'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/' + base,
        'https://raw.githubusercontent.com/spa5k/tafsir_api/main/' + base,
        'https://cdn.statically.io/gh/spa5k/tafsir_api/main/' + base,
    ], tries=4).decode('utf-8'))
    items = obj.get('ayahs') if isinstance(obj, dict) else obj
    if not items:
        raise RuntimeError('empty tafsir for surah %d' % n)
    texts = [''] * count
    for k, it in enumerate(items):
        if isinstance(it, dict):
            num = it.get('ayah') or it.get('ayah_number') or it.get('number') or it.get('verse') or (k + 1)
            txt = it.get('text') or it.get('tafsir') or ''
        else:
            num, txt = k + 1, str(it)
        try:
            num = int(num)
        except Exception:  # noqa
            num = k + 1
        if 1 <= num <= count:
            texts[num - 1] = clean(txt)
    if not any(texts):
        raise RuntimeError('tafsir text missing for surah %d' % n)
    with open('assets/tafsir/%d.json' % n, 'w', encoding='utf-8') as f:
        json.dump(texts, f, ensure_ascii=False, separators=(',', ':'))
    return sum(len(x) for x in texts)


os.makedirs('assets/tafsir', exist_ok=True)
counts = {s['n']: len(s['a']) for s in out}
chars = 0
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
    futs = {ex.submit(tafsir_surah, n, counts[n]): n for n in range(1, 115)}
    for fu in concurrent.futures.as_completed(futs):
        chars += fu.result()
print('Tafsir OK: 114 surahs, %d chars' % chars)

# ---------- Quran font (optional) ----------
try:
    data = fetch(['https://github.com/google/fonts/raw/main/ofl/amiriquran/AmiriQuran-Regular.ttf'], tries=3)
    if len(data) > 50000 and data[:4] in (b'\x00\x01\x00\x00', b'true', b'OTTO'):
        os.makedirs('assets/fonts', exist_ok=True)
        with open('assets/fonts/AmiriQuran.ttf', 'wb') as f:
            f.write(data)
        pub = open('pubspec.yaml', encoding='utf-8').read()
        if 'AmiriQuran' not in pub:
            pub = pub.rstrip('\n') + '\n  fonts:\n    - family: AmiriQuran\n      fonts:\n        - asset: assets/fonts/AmiriQuran.ttf\n'
            open('pubspec.yaml', 'w', encoding='utf-8').write(pub)
        print('Font OK')
    else:
        print('WARNING: font file looks invalid, skipping')
except Exception as e:  # noqa
    print('WARNING: font download skipped:', e)

# ---------- Android manifest ----------
mp = 'android/app/src/main/AndroidManifest.xml'
m = open(mp, encoding='utf-8').read()
m = re.sub(r'android:label="[^"]*"', 'android:label="المسبحة"', m, count=1)
perms = ''
for p in ('android.permission.INTERNET', 'android.permission.RECORD_AUDIO', 'android.permission.POST_NOTIFICATIONS', 'android.permission.RECEIVE_BOOT_COMPLETED', 'android.permission.VIBRATE'):
    if p not in m:
        perms += '    <uses-permission android:name="%s"/>\n' % p
intents = (
    '<intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>'
    '<intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent>'
    '<intent><action android:name="android.speech.RecognitionService"/></intent>'
)
if '</queries>' in m:
    m = m.replace('</queries>', intents + '</queries>', 1)
else:
    perms += '    <queries>' + intents + '</queries>\n'
m = m.replace('<application', perms + '    <application', 1)
if 'ScheduledNotificationReceiver' not in m:
    recv = (
        '<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>'
        '<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">'
        '<intent-filter>'
        '<action android:name="android.intent.action.BOOT_COMPLETED"/>'
        '<action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>'
        '<action android:name="android.intent.action.QUICKBOOT_POWERON"/>'
        '<action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>'
        '</intent-filter></receiver>'
    )
    m = m.replace('</application>', recv + '</application>', 1)
open(mp, 'w', encoding='utf-8').write(m)
print('Manifest patched')

# ---------- minSdk ----------
for gp in glob.glob('android/app/build.gradle*'):
    g = open(gp, encoding='utf-8').read()
    g2 = re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 23', g)
    g2 = re.sub(r'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion 23', g2)
    if 'coreLibraryDesugaring' not in g2:
        if gp.endswith('.kts'):
            g2 = re.sub(r'compileOptions\s*\{', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', g2, count=1)
            g2 += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")\n}\n'
        else:
            g2 = re.sub(r'compileOptions\s*\{', 'compileOptions {\n        coreLibraryDesugaringEnabled true', g2, count=1)
            g2 += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.0.4'\n}\n"
    open(gp, 'w', encoding='utf-8').write(g2)
    print('minSdk patched in', gp, g != g2)
